import 'package:fl_clash/features/routing/connection_selection.dart';
import 'package:fl_clash/features/routing/geography.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

TrackerInfo connection(
  String id,
  int bytes,
  int seconds, {
  Metadata? metadata,
}) => TrackerInfo(
  id: id,
  upload: bytes,
  start: DateTime.utc(2026).add(Duration(seconds: seconds)),
  metadata:
      metadata ??
      const Metadata(
        host: 'example.test',
        network: 'tcp',
        destinationPort: '443',
      ),
  chains: const ['🇯🇵 Tokyo 01', 'Proxy'],
  rule: 'MATCH',
  rulePayload: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a selector ending in DIRECT stays direct; proxy hops exclude group labels',
    () {
      expect(isDirectRoutingChain(['DIRECT', 'Select']), isTrue);
      expect(routingProxyHops(['DIRECT', 'Select'], {'Select'}), isEmpty);
      expect(isDirectRoutingChain(['PASS', 'Select']), isTrue);
      expect(routingProxyHops(['Tokyo', 'Hong Kong', 'Select'], {'Select'}), [
        'Hong Kong',
        'Tokyo',
      ]);
      expect(isDirectRoutingChain(['Tokyo', 'Select']), isFalse);
    },
  );

  test(
    'largest active transfer wins; idle snapshots choose latest valid connection',
    () {
      final selector = RoutingConnectionSelector();
      expect(
        selector.select([
          connection('old', 10000, 1),
          connection('new', 10, 2),
        ])?.id,
        'old',
      );
      expect(
        selector.select([
          connection('old', 10000, 1),
          connection('new', 110, 2),
        ])?.id,
        'new',
      );
      expect(
        selector.select([
          connection('old', 10000, 1),
          connection('new', 110, 2),
        ])?.id,
        'new',
      );
      expect(selector.select([]), isNull);
      expect(selector.select([connection('old', 1, 1)])?.id, 'old');
    },
  );

  test('DNS, core and GeoIP probes cannot displace user connections', () {
    final selector = RoutingConnectionSelector();
    expect(
      selector.select([
        connection(
          'dns',
          999999,
          10,
          metadata: const Metadata(host: 'dns.example', destinationPort: '53'),
        ),
        connection(
          'core',
          999999,
          10,
          metadata: const Metadata(host: 'example.test', process: 'mihomo'),
        ),
        connection(
          'geoip',
          999999,
          10,
          metadata: const Metadata(host: 'api.ipify.org'),
        ),
        connection('real', 100, 1),
      ])?.id,
      'real',
    );
  });

  test('large snapshots use the same active-selection rules', () async {
    final selector = RoutingConnectionSelector();
    final connections = [for (var i = 0; i < 1000; i++) connection('$i', i, i)];
    expect((await selector.selectAsync(connections))?.id, '999');
    selector.clear();
    expect(await selector.selectAsync([]), isNull);
  });

  test(
    'local geography resolves aliases and flags without inventing unknown locations',
    () async {
      final geo = await RoutingGeography.load();
      expect(geo.land, isNotEmpty);
      expect(geo.countries.length, greaterThan(230));
      expect(geo.country('uk')?.code, 'GB');
      expect(geo.geoIps(['LAN', 'JP'])?.code, 'JP');
      expect(geo.node('🇯🇵 Tokyo 01')?.code, 'JP');
      expect(geo.node('香港 01')?.code, 'HK');
      expect(geo.node('US 02')?.code, 'US');
      expect(geo.node('business 01'), isNull);
      expect(geo.node('unknown 01'), isNull);
      expect(geo.node('Japan Singapore'), isNull);
    },
  );
}
