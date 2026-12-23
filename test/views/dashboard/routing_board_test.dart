import 'package:fl_clash/ui/routing_map.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'dart:convert';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/routing/geography.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/widgets/routing_board.dart';
import 'package:fl_clash/views/dashboard/widgets/routing_card_body.dart';
import 'package:fl_clash/views/dashboard/widgets/routing_detail.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

class _Ips extends OutboundIpProbe {
  int watchers = 0;
  @override
  RoutedProbeState<String, IpInfo> build() => const RoutedProbeState({});
  @override
  void watch(String target) => watchers++;
  @override
  void unwatch(String target) => watchers--;
}

TrackerInfo sample() => TrackerInfo(
  id: 1,
  upload: 1024,
  download: 2048,
  start: DateTime.utc(2026),
  metadata: const Metadata(
    host: 'example.test',
    destinationIP: '203.0.113.24',
    sourceIP: '192.0.2.10',
    destinationPort: '443',
    network: 'tcp',
    sourceGeoIP: ['CN'],
    destinationGeoIP: ['US'],
  ),
  chains: const ['🇯🇵 Tokyo 01', 'Proxy'],
  rule: 'DOMAIN',
  rulePayload: 'example.test',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late RoutingGeography geography;
  setUpAll(() async {
    geography = await RoutingGeography.load();
  });

  testWidgets(
    'polls only when foreground, active and visible; resumes and survives errors',
    (tester) async {
      tester.view.physicalSize = const Size(430, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [
          isStartProvider.overrideWithValue(true),
          suspendProvider.overrideWithValue(false),
          coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
          routeTrackerProvider.overrideWithBuild((_, _) => const RouteState()),
          outboundIpProbeProvider.overrideWith(_Ips.new),
        ],
      );
      globalState.container = container;
      addTearDown(container.dispose);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var calls = 0;
      var fail = false;
      var empty = false;
      var active = true;
      late StateSetter update;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(
            child: StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return PageActivityScope(
                  isActive: active,
                  child: Scaffold(
                    title: 'Test',
                    body: ListView(
                      controller: scroll,
                      children: [
                        const SizedBox(height: 800),
                        RoutingBoardCard(
                          countryReader: (_) async => const {},
                          connectionsReader: () async {
                            calls++;
                            if (fail) throw StateError('unavailable');
                            return empty ? [] : [sample()];
                          },
                        ),
                        const SizedBox(height: 1000),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(calls, 0);
      expect(
        (container.read(outboundIpProbeProvider.notifier) as _Ips).watchers,
        0,
      );
      scroll.jumpTo(650);
      await tester.pump();
      await tester.pump();
      expect(calls, 1);
      expect(
        (container.read(outboundIpProbeProvider.notifier) as _Ips).watchers,
        1,
      );
      expect(find.text('🇯🇵 Tokyo 01'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(calls, 2);
      update(() => active = false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(calls, 2);
      update(() => active = true);
      await tester.pump();
      await tester.pump();
      expect(calls, 3);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 6));
      expect(calls, 3);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(calls, 4);
      await tester.tap(find.text('🇯🇵 Tokyo 01'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RoutingDetailView), findsOneWidget);
      final covered = calls;
      await tester.pump(const Duration(seconds: 6));
      expect(calls, covered);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(calls, greaterThan(covered));
      fail = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('Connection information unavailable'), findsOneWidget);
      fail = false;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('🇯🇵 Tokyo 01'), findsOneWidget);
      empty = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('No active connection'), findsOneWidget);
      expect(find.text('Direct'), findsNothing);
      scroll.jumpTo(1300);
      await tester.pump();
      final stopped = calls;
      await tester.pump(const Duration(seconds: 6));
      expect(calls, stopped);
      expect(
        (container.read(outboundIpProbeProvider.notifier) as _Ips).watchers,
        0,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'routing privacy defaults to visible and survives settings serialization',
    () {
      expect(AppSettingProps.fromJson({}).hideRouteInfo, isFalse);
      const hidden = AppSettingProps(hideRouteInfo: true);
      expect(
        AppSettingProps.fromJson(
          jsonDecode(jsonEncode(hidden)) as Map<String, dynamic>,
        ).hideRouteInfo,
        isTrue,
      );
      expect(hidden.hideIp, isFalse);
    },
  );

  testWidgets(
    'eye masks all three route values, remembers state and preserves global IP privacy',
    (tester) async {
      tester.view.physicalSize = const Size(430, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [
          isStartProvider.overrideWithValue(true),
          suspendProvider.overrideWithValue(false),
          coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
          routeTrackerProvider.overrideWithBuild((_, _) => const RouteState()),
          outboundIpProbeProvider.overrideWith(_Ips.new),
        ],
      );
      globalState.container = container;
      container.listen(appSettingProvider, (_, _) {});
      addTearDown(container.dispose);
      var calls = 0;
      Future<void> show() async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: TestApp(
              child: Scaffold(
                title: 'Test',
                body: ListView(
                  children: [
                    RoutingBoardCard(
                      countryReader: (_) async => const {},
                      connectionsReader: () async {
                        calls++;
                        return [sample()];
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      }

      await show();
      expect(find.text('192.0.2.10'), findsOneWidget);
      expect(find.text('🇯🇵 Tokyo 01'), findsOneWidget);
      expect(find.text('example.test'), findsOneWidget);
      expect(tester.widget<RoutingMap>(find.byType(RoutingMap)).globe, isFalse);
      final map = find.byType(RoutingMap);
      final flatHeight = tester.getSize(map).height;
      final routeCard = find.byType(RoutingCardBody);
      final flatCardHeight = tester.getSize(routeCard).height;
      await tester.tap(find.byTooltip('Show globe'));
      await tester.pump();
      expect(tester.widget<RoutingMap>(find.byType(RoutingMap)).globe, isTrue);
      await tester.pump(const Duration(milliseconds: 140));
      expect(tester.getSize(map).height, greaterThan(flatHeight));
      expect(tester.getSize(map).height, lessThan(206));
      await tester.pump(const Duration(milliseconds: 160));
      expect(tester.getSize(map).height, 206);
      expect(tester.getSize(routeCard).height, greaterThan(flatCardHeight));
      expect(find.byType(RoutingDetailView), findsNothing);
      await tester.tap(find.text('example.test'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      final shownDetailMap = tester.widget<RoutingMap>(
        find.descendant(
          of: find.byType(RoutingDetailView),
          matching: find.byType(RoutingMap),
        ),
      );
      expect(shownDetailMap.globe, isTrue);
      expect(shownDetailMap.interactiveGlobe, isTrue);
      expect(shownDetailMap.horizonGlobe, isFalse);
      expect(shownDetailMap.height, 228);
      Navigator.of(tester.element(find.byType(RoutingDetailView))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.byTooltip('Show flat map'));
      await tester.pump();
      expect(tester.widget<RoutingMap>(find.byType(RoutingMap)).globe, isFalse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSize(map).height, flatHeight);
      expect(tester.getSize(routeCard).height, flatCardHeight);
      await tester.tap(find.byTooltip('Hide routing information'));
      await tester.pump();
      expect(container.read(appSettingProvider).hideRouteInfo, isTrue);
      expect(find.text('*****'), findsNWidgets(3));
      expect(find.text('192.0.2.10'), findsNothing);
      expect(find.text('🇯🇵 Tokyo 01'), findsNothing);
      expect(find.text('example.test'), findsNothing);
      expect(find.byType(RoutingDetailView), findsNothing);
      final hiddenCalls = calls;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(calls, greaterThan(hiddenCalls));
      expect(find.text('*****'), findsNWidgets(3));
      await tester.pumpWidget(const SizedBox.shrink());
      await show();
      expect(find.text('*****'), findsNWidgets(3));
      container
          .read(appSettingProvider.notifier)
          .update((value) => value.copyWith(hideIp: true));
      await tester.pump();
      await tester.tap(find.byTooltip('Show routing information'));
      await tester.pump();
      expect(container.read(appSettingProvider).hideRouteInfo, isFalse);
      expect(container.read(appSettingProvider).hideIp, isTrue);
      expect(find.text('*****'), findsOneWidget);
      expect(find.text('192.0.2.10'), findsNothing);
      expect(find.text('🇯🇵 Tokyo 01'), findsOneWidget);
      expect(find.text('example.test'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('detail honors hide IP and keeps missing data explicit', (
    tester,
  ) async {
    final container = ProviderContainer();
    globalState.container = container;
    container.listen(appSettingProvider, (_, _) {});
    container
        .read(appSettingProvider.notifier)
        .update((value) => value.copyWith(hideIp: true));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: RoutingDetailView(
            connection: sample(),
            direct: const IpInfo(ip: '192.0.2.20', countryCode: 'CN'),
            from: null,
            via: null,
            to: null,
            land: const [],
            stops: const [],
            node: 'Tokyo 01',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('192.0.2.20'), findsNothing);
    expect(find.text('192.0.2.10'), findsNothing);
    expect(find.text('*****'), findsWidgets);
    expect(find.text('Unknown'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'horizon card globe and interactive 360 detail globe handle theme, pan inertia, double-tap, rapid switch and reduced motion',
    (tester) async {
      const routeA = <RouteMapPoint?>[
        RouteMapPoint(114.1, 22.5),
        RouteMapPoint(114.2, 22.3),
        RouteMapPoint(-122.4, 37.8),
      ];
      const routeB = <RouteMapPoint?>[
        RouteMapPoint(116.4, 39.9),
        RouteMapPoint(103.8, 1.35),
        RouteMapPoint(-0.1, 51.5),
      ];
      var stops = routeA;
      var horizon = true;
      var interactive = false;
      var dark = false;
      var disableAnimations = false;
      late StateSetter update;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return TestApp(
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              child: MediaQuery(
                data: MediaQueryData(disableAnimations: disableAnimations),
                child: SizedBox(
                  width: 360,
                  child: RoutingCardBody(
                    land: geography.land,
                    stops: stops,
                    title: 'Route',
                    from: '113.88.*',
                    via: 'HK IPLC',
                    to: 'github.com',
                    globe: true,
                    onTap: null,
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final cardMap = tester.widget<RoutingMap>(find.byType(RoutingMap));
      expect(cardMap.globe, isTrue);
      expect(cardMap.horizonGlobe, isTrue);
      expect(cardMap.interactiveGlobe, isFalse);

      update(() {
        stops = routeB;
        dark = true;
      });
      await tester.pump(const Duration(milliseconds: 120));
      update(() => stops = routeA);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return TestApp(
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              child: MediaQuery(
                data: MediaQueryData(disableAnimations: disableAnimations),
                child: Center(
                  child: SizedBox(
                    width: 300,
                    height: 228,
                    child: RoutingMap(
                      land: geography.land,
                      stops: stops,
                      height: 228,
                      globe: true,
                      horizonGlobe: horizon,
                      interactiveGlobe: interactive,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
      update(() {
        horizon = false;
        interactive = true;
      });
      await tester.pump();
      await tester.fling(find.byType(RoutingMap), const Offset(90, -35), 600);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 600));

      final center = tester.getCenter(find.byType(RoutingMap));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);

      update(() {
        disableAnimations = true;
        stops = routeB;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    },
  );
}
