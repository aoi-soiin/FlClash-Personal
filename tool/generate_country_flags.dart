import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';

void main() {
  final manifestFile = File('assets_source/flags/sources.json');
  final manifest =
      jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
  var count = 0;
  for (final entry in manifest['flags'] as List<dynamic>) {
    final flag = entry as Map<String, dynamic>;
    final sourcePath = flag['sourceAsset'] as String?;
    if (sourcePath == null) continue;
    final source = File(sourcePath).readAsBytesSync();
    if (sha256.convert(source).toString() != flag['sourceSha256']) {
      throw StateError('Flag source checksum mismatch: $sourcePath');
    }
    final bytes = encodeSvg(
      xml: utf8.decode(source),
      debugName: sourcePath,
      enableClippingOptimizer: false,
      enableMaskingOptimizer: false,
      enableOverdrawOptimizer: false,
    );
    File(flag['asset'] as String).writeAsBytesSync(bytes);
    flag['sha256'] = sha256.convert(bytes).toString();
    count++;
  }
  manifestFile.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(manifest)}\n',
  );
  stdout.writeln('Precompiled $count local flag assets.');
}
