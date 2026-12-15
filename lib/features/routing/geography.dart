import 'dart:convert';

import 'package:fl_clash/ui/routing_map.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class RouteCountry {
  const RouteCountry(this.code, this.names, this.point);
  final String code;
  final Map<String, String> names;
  final RouteMapPoint point;

  String label(String language) => names[language] ?? names['en'] ?? code;
}

class RoutingGeography {
  RoutingGeography(this.land, this.countries, this.aliases);
  final List<List<Offset>> land;
  final Map<String, RouteCountry> countries;
  final Map<String, String> aliases;

  static Future<RoutingGeography>? _cached;
  static Future<RoutingGeography> load() => _cached ??= _load();

  static Future<RoutingGeography> _load() async {
    try {
      final data = await Future.wait([
        rootBundle.loadString('assets/data/routing/land.json'),
        rootBundle.loadString('assets/data/routing/countries.json'),
      ]);
      return await compute(_decode, data);
    } catch (_) {
      _cached = null;
      rethrow;
    }
  }

  static RoutingGeography _decode(List<String> data) {
    final rawLand = jsonDecode(data[0]) as List;
    final rawCountries = jsonDecode(data[1]) as Map<String, dynamic>;
    final countries = <String, RouteCountry>{};
    final aliases = <String, String>{};
    for (final entry in rawCountries.entries) {
      final row = entry.value as Map<String, dynamic>;
      countries[entry.key] = RouteCountry(
        entry.key,
        {'en': row['en'] as String, 'zh': row['zh'] as String},
        RouteMapPoint(
          (row['lon'] as num).toDouble(),
          (row['lat'] as num).toDouble(),
        ),
      );
      for (final name in row['aliases'] as List) {
        aliases[(name as String).toLowerCase()] = entry.key;
      }
    }
    aliases.addAll({
      '香港': 'HK',
      '台湾': 'TW',
      '澳门': 'MO',
      '日本': 'JP',
      '美国': 'US',
      '英国': 'GB',
      '韩国': 'KR',
      '新加坡': 'SG',
      '东京': 'JP',
      '大阪': 'JP',
      '洛杉矶': 'US',
      '硅谷': 'US',
      '伦敦': 'GB',
      '首尔': 'KR',
      '台北': 'TW',
      'tokyo': 'JP',
      'osaka': 'JP',
      'seoul': 'KR',
      'london': 'GB',
      'los angeles': 'US',
      'silicon valley': 'US',
      'uk': 'GB',
    });
    return RoutingGeography(
      [
        for (final polygon in rawLand)
          [
            for (final point in polygon as List)
              Offset(
                (point[0] as num).toDouble(),
                (point[1] as num).toDouble(),
              ),
          ],
      ],
      countries,
      aliases,
    );
  }

  RouteCountry? country(String value) {
    final code = value.trim().toUpperCase();
    return countries[code == 'UK' ? 'GB' : code] ??
        countries[aliases[value.trim().toLowerCase()]];
  }

  RouteCountry? geoIps(List<String> values) {
    for (final value in values) {
      final match = country(value);
      if (match != null) return match;
    }
    return null;
  }

  final _nodeCache = <String, RouteCountry?>{};

  RouteCountry? node(String name) {
    if (_nodeCache.containsKey(name)) return _nodeCache[name];
    if (_nodeCache.length >= 128) _nodeCache.remove(_nodeCache.keys.first);
    return _nodeCache[name] = _node(name);
  }

  RouteCountry? _node(String name) {
    final runes = name.runes.toList();
    for (var i = 1; i < runes.length; i++) {
      final a = runes[i - 1] - 0x1f1e6;
      final b = runes[i] - 0x1f1e6;
      if (a >= 0 && a < 26 && b >= 0 && b < 26) {
        final match = country(String.fromCharCodes([a + 65, b + 65]));
        if (match != null) return match;
      }
    }
    final lower = name.toLowerCase();
    final matches = <RouteCountry>{};
    for (final entry in aliases.entries) {
      final alias = entry.key;
      final pattern = RegExp(
        RegExp(r'[\u3400-\u9fff\u3040-\u30ff\uac00-\ud7af]').hasMatch(alias)
            ? RegExp.escape(alias)
            : '(?:^|[^a-z])${RegExp.escape(alias)}(?:\u0024|[^a-z])',
      );
      if (pattern.hasMatch(lower) && countries[entry.value] != null) {
        matches.add(countries[entry.value]!);
      }
    }
    if (matches.length == 1) return matches.single;
    if (matches.length > 1) return null;
    for (final token in name.split(RegExp(r'[^A-Z]+'))) {
      final match = country(token);
      if (token.length == 2 && match != null) return match;
    }
    return null;
  }
}
