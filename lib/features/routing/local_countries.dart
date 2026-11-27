import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

class LocalRouteCountries {
  LocalRouteCountries(this.databasePath);
  final Future<String> Function() databasePath;
  final _pages = <int, Uint8List>{};
  final _answers = <String, List<String>>{};
  RandomAccessFile? _file;
  FileStat? _stamp;
  String? _openedPath;

  int get bufferedBytes =>
      _pages.values.fold(0, (sum, page) => sum + page.length);
  Future<void> _tail = Future.value();
  bool _closed = false;
  int _length = 0;
  int _count = 0;
  int _bits = 0;
  int _version = 0;
  int _treeBytes = 0;
  int _budget = 0;

  Future<Map<String, List<String>>> lookupAll(List<String> addresses) {
    final task = _tail.then((_) async {
      if (_closed || addresses.isEmpty) return <String, List<String>>{};
      try {
        await _open();
        final result = <String, List<String>>{};
        for (final text in addresses.take(4)) {
          final ip = InternetAddress.tryParse(text);
          if (ip == null) continue;
          final cached = _answers.remove(text);
          final answer = cached ?? await _lookup(ip);
          if (_answers.length >= 128) _answers.remove(_answers.keys.first);
          _answers[text] = answer;
          result[text] = answer;
        }
        return result;
      } on FileSystemException {
        return <String, List<String>>{};
      } on FormatException {
        return <String, List<String>>{};
      } on TypeError {
        return <String, List<String>>{};
      } on RangeError {
        return <String, List<String>>{};
      }
    });
    _tail = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  Future<void> _open() async {
    final path = await databasePath();
    final stamp = await File(path).stat();
    if (stamp.type != FileSystemEntityType.file) {
      throw const FormatException('GeoIP file unavailable');
    }
    if (_file != null &&
        _openedPath == path &&
        _stamp?.size == stamp.size &&
        _stamp?.modified == stamp.modified) {
      return;
    }
    await _file?.close();
    _file = null;
    _pages.clear();
    _answers.clear();
    _stamp = null;
    _file = await File(path).open();
    _length = stamp.size;
    final size = math.min(_length, 128 * 1024);
    final tail = await _read(_length - size, size);
    const marker = [
      0xab,
      0xcd,
      0xef,
      77,
      97,
      120,
      77,
      105,
      110,
      100,
      46,
      99,
      111,
      109,
    ];
    var found = -1;
    for (var i = tail.length - marker.length; i >= 0; i--) {
      if (tail[i] != marker[0]) continue;
      var same = true;
      for (var j = 1; j < marker.length; j++) {
        if (tail[i + j] != marker[j]) {
          same = false;
          break;
        }
      }
      if (same) {
        found = _length - size + i + marker.length;
        break;
      }
    }
    if (found < 0) throw const FormatException('Invalid GeoIP metadata');
    _budget = 2048;
    final (metadata, _) = await _decode(found, found, 0);
    if (metadata is! Map) throw const FormatException('Invalid GeoIP metadata');
    _count = metadata['node_count'] as int;
    _bits = metadata['record_size'] as int;
    _version = metadata['ip_version'] as int;
    _treeBytes = _count * (_bits ~/ 4);
    if (![24, 28, 32].contains(_bits) ||
        ![4, 6].contains(_version) ||
        _count <= 0 ||
        _treeBytes + 16 >= _length) {
      throw const FormatException('Unsupported GeoIP tree');
    }
    _openedPath = path;
    _stamp = stamp;
  }

  Future<Uint8List> _read(int offset, int length) async {
    if (offset < 0 ||
        length < 0 ||
        length > 128 * 1024 ||
        offset + length > _length) {
      {
        throw const FormatException('GeoIP bounds');
      }
    }
    final output = Uint8List(length);
    var copied = 0;
    while (copied < length) {
      final at = offset + copied;
      final page = at ~/ 4096;
      var bytes = _pages.remove(page);
      if (bytes == null) {
        await _file!.setPosition(page * 4096);
        bytes = await _file!.read(math.min(4096, _length - page * 4096));
        if (_pages.length >= 16) _pages.remove(_pages.keys.first);
      }
      _pages[page] = bytes;
      final skip = at % 4096;
      final count = math.min(length - copied, bytes.length - skip);
      if (count <= 0) throw const FormatException('Truncated GeoIP file');
      output.setRange(copied, copied + count, bytes, skip);
      copied += count;
    }
    return output;
  }

  Future<int> _uint(int offset, int count) async {
    var value = 0;
    for (final byte in await _read(offset, count)) {
      value = (value << 8) | byte;
    }
    return value;
  }

  Future<List<String>> _lookup(InternetAddress address) async {
    final raw = address.rawAddress;
    if (_version == 4 && raw.length != 4) return const [];
    final bytes = _version == 6 && raw.length == 4
        ? [...List.filled(12, 0), ...raw]
        : raw;
    var node = 0;
    for (var bit = 0; bit < bytes.length * 8 && node < _count; bit++) {
      final right = (bytes[bit ~/ 8] >> (7 - bit % 8)) & 1;
      final offset = node * (_bits ~/ 4);
      if (_bits == 28) {
        final middle = await _uint(offset + 3, 1);
        node = right == 0
            ? ((middle & 0xf0) << 20) | await _uint(offset, 3)
            : ((middle & 0x0f) << 24) | await _uint(offset + 4, 3);
      } else {
        node = await _uint(offset + right * (_bits ~/ 8), _bits ~/ 8);
      }
    }
    if (node < _count + 16) return const [];
    _budget = 2048;
    final (record, _) = await _decode(
      _treeBytes + node - _count,
      _treeBytes + 16,
      0,
    );
    final values = record is List ? record : [record];
    final codes = <String>{};
    void add(Object? value) {
      if (value is String && RegExp(r'^[a-zA-Z]{2}$').hasMatch(value)) {
        codes.add(value.toUpperCase());
      }
    }

    for (final value in values) {
      add(value);
      if (value is Map) {
        add(value['country_code']);
        for (final key in [
          'country',
          'registered_country',
          'represented_country',
        ]) {
          final country = value[key];
          add(country is Map ? country['iso_code'] : country);
        }
      }
    }
    return codes.toList(growable: false);
  }

  Future<(Object?, int)> _decode(int offset, int base, int depth) async {
    if (--_budget < 0 || depth > 24) {
      throw const FormatException('GeoIP record limit');
    }
    final control = await _uint(offset++, 1);
    var type = control >> 5;
    if (type == 0) type = await _uint(offset++, 1) + 7;
    var size = control & 31;
    if (type == 1) {
      final bytes = (size >> 3) + 1;
      final high = bytes == 4 ? 0 : (size & 7) << (bytes * 8);
      final pointer = high | await _uint(offset, bytes);
      final bias = bytes == 2
          ? 2048
          : bytes == 3
          ? 526336
          : 0;
      final (value, _) = await _decode(base + pointer + bias, base, depth + 1);
      return (value, offset + bytes);
    }
    if (size >= 29) {
      final bytes = size - 28;
      size =
          (bytes == 1
              ? 29
              : bytes == 2
              ? 285
              : 65821) +
          await _uint(offset, bytes);
      offset += bytes;
    }
    if (type == 7 || type == 11) {
      if (size > 256) throw const FormatException('GeoIP collection limit');
      final list = <Object?>[];
      final map = <String, Object?>{};
      for (var i = 0; i < size; i++) {
        if (type == 7) {
          final (key, next) = await _decode(offset, base, depth + 1);
          offset = next;
          final (value, end) = await _decode(offset, base, depth + 1);
          offset = end;
          if (key is! String) throw const FormatException('GeoIP map key');
          map[key] = value;
        } else {
          final (value, next) = await _decode(offset, base, depth + 1);
          offset = next;
          list.add(value);
        }
      }
      return (type == 7 ? map : list, offset);
    }
    if (type == 14) return (size != 0, offset);
    if (size > 16384) throw const FormatException('GeoIP scalar limit');
    final bytes = await _read(offset, size);
    final Object? value;
    switch (type) {
      case 2:
        value = utf8.decode(bytes);
      case 4:
        value = bytes;
      case 3:
        value = ByteData.sublistView(bytes).getFloat64(0);
      case 15:
        value = ByteData.sublistView(bytes).getFloat32(0);
      case 5 || 6 || 8 || 9 || 10:
        value = await _uint(offset, size);
      default:
        throw const FormatException('Unsupported GeoIP value');
    }
    return (value, offset + size);
  }

  Future<void> close() async {
    _closed = true;
    await _tail;
    await _file?.close();
    _file = null;
    _pages.clear();
    _answers.clear();
  }
}
