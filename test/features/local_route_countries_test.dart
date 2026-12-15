import 'dart:io';

import 'package:fl_clash/features/routing/local_countries.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'existing local database fills public IPv4 and IPv6 countries with bounded cache',
    () async {
      final reader = LocalRouteCountries(
        () async => 'assets/data/GEOIP.metadb',
      );
      try {
        final answers = await reader.lookupAll([
          '1.1.1.1',
          '8.8.8.8',
          '120.133.8.1',
          '45.59.185.107',
        ]);
        expect(answers['1.1.1.1'], contains('AU'));
        expect(answers['8.8.8.8'], contains('US'));
        expect(answers['120.133.8.1'], contains('CN'));
        expect(answers['45.59.185.107'], contains('US'));
        final ipv6 = await reader.lookupAll(['2001:4860:4860::8888']);
        expect(ipv6.values.single, contains('US'));
        expect(reader.bufferedBytes, lessThanOrEqualTo(65536));
        expect(await reader.lookupAll(['8.8.8.8']), {
          '8.8.8.8': ['US'],
        });
      } finally {
        await reader.close();
      }
      expect(reader.bufferedBytes, 0);
      expect(await reader.lookupAll(['8.8.8.8']), isEmpty);
    },
  );

  test(
    'private addresses and names never receive invented countries',
    () async {
      final reader = LocalRouteCountries(
        () async => 'assets/data/GEOIP.metadb',
      );
      try {
        final values = await reader.lookupAll([
          '192.168.1.1',
          '127.0.0.1',
          '198.18.0.1',
          'example.com',
        ]);
        expect(values['192.168.1.1'], isEmpty);
        expect(values['127.0.0.1'], isEmpty);
        expect(values['198.18.0.1'], isEmpty);
        expect(values.containsKey('example.com'), isFalse);
      } finally {
        await reader.close();
      }
    },
  );

  test(
    'missing and corrupt files degrade without leaking a file handle',
    () async {
      final directory = await Directory.systemTemp.createTemp('route-country');
      try {
        final file = File('${directory.path}/broken.mmdb');
        await file.writeAsBytes([0, 1, 2]);
        final reader = LocalRouteCountries(() async => file.path);
        expect(await reader.lookupAll(['8.8.8.8']), isEmpty);
        await reader.close();
        await file.delete();
        final missing = LocalRouteCountries(() async => file.path);
        expect(await missing.lookupAll(['8.8.8.8']), isEmpty);
        await missing.close();
      } finally {
        final leftover = File('${directory.path}/broken.mmdb');
        if (await leftover.exists()) await leftover.delete();
        await directory.delete();
      }
    },
  );
}
