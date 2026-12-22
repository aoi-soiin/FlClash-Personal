import 'package:fl_clash/core/service_probe.dart' show routedOutbound;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/service.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/status_settings.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:fl_clash/views/dashboard/widgets/current_outbound.dart';
import 'package:fl_clash/views/dashboard/widgets/current_outbound_toggle.dart';
import 'package:fl_clash/views/dashboard/widgets/run_status.dart';
import 'package:fl_clash/views/dashboard/widgets/status_backdrop.dart';
import 'package:fl_clash/views/dashboard/widgets/status_card.dart';
import 'package:fl_clash/views/profiles/profiles.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../helpers/glyph_finders.dart';
import '../../helpers/host_scaffold.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

const _profile = Profile(
  id: 1,
  label: 'Home',
  autoUpdateDuration: Duration.zero,
);
const _other = Profile(id: 2, label: 'Work', autoUpdateDuration: Duration.zero);
const _cardBounds = Key('card bounds');

class _RecordingSetupAction extends SetupAction {
  final requests = <bool>[];

  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) {
    requests.add(running);
    ref.read(runTimeProvider.notifier).value = running ? 1 : null;
    return Future.value(true);
  }
}

class _WatchedIps extends OutboundIpProbe {
  final watched = <String>[];

  @override
  RoutedProbeState<String, IpInfo> build() => const RoutedProbeState({});

  @override
  void watch(String target) => watched.add(target);

  @override
  void unwatch(String target) {}
}

Widget _card(DashboardDensity density) {
  final card = SizedBox(
    width: density.isDesktop ? 600 : 380,
    height: density.isDesktop ? 208 : null,
    child: DashboardDensityScope(
      density: density,
      scale: 1,
      child: const RepaintBoundary(key: _cardBounds, child: StatusCard()),
    ),
  );
  return HostScaffold(
    body: density.isDesktop ? card : SingleChildScrollView(child: card),
  );
}

void main() {
  late ProviderContainer container;
  _WatchedIps? ips;
  late _RecordingSetupAction action;

  ProviderContainer containerWith({
    List<Profile> profiles = const [_profile, _other],
    bool suspended = false,
    int? runTime,
    bool connected = false,
    StatusCardStyle style = StatusCardStyle.classic,
    bool exitAddress = false,
  }) => ProviderContainer(
    overrides: [
      initProvider.overrideWithBuild((_, _) => true),
      if (connected)
        coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
      runTimeProvider.overrideWithBuild((_, _) => runTime),
      profilesProvider.overrideWith(() => TestProfiles(profiles)),
      currentProfileIdProvider.overrideWithBuild(
        (_, _) => profiles.firstOrNull?.id,
      ),
      appSettingProvider.overrideWithBuild(
        (_, _) => AppSettingProps(
          statusCardStyle: style,
          statusCardExitAddress: exitAddress,
          trafficStatistics: false,
        ),
      ),
      outboundIpProbeProvider.overrideWith(() => ips = _WatchedIps()),
      ipQualityProvider.overrideWith((_, _) async => throw StateError('')),
      setupActionProvider.overrideWith(() => action = _RecordingSetupAction()),
      suspendProvider.overrideWithValue(suspended),
    ],
  );

  setUp(() => ips = null);

  tearDown(() => container.dispose());

  Future<void> pumpCard(
    WidgetTester tester, {
    DashboardDensity density = DashboardDensity.mobile,
    bool reduceMotion = false,
  }) async {
    globalState.container = container;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).copyWith(disableAnimations: reduceMotion),
          child: TestApp(locale: const Locale('en'), child: _card(density)),
        ),
      ),
    );
    await tester.pump();
  }

  Finder startButton() => find.descendant(
    of: find.byType(OutboundStartToggle),
    matching: find.byType(PressRegion),
  );

  testWidgets(
    'animation leaves semantics and time alone and replay leaves the card idle',
    (tester) async {
      container = containerWith(connected: true);
      final view = container.read(androidServiceViewProvider.notifier);
      void display(int seq, bool wanted) => view.display(
        ServiceObservation.fromSnapshot(1, {
          'seq': seq,
          'intent': 1,
          'wanted': wanted,
          'paused': false,
          'settled': !wanted,
        }),
      );
      display(1, false);
      await pumpCard(tester);
      view.animate(true);
      await tester.pump();
      expect(
        tester
            .widget<OutboundStartToggle>(find.byType(OutboundStartToggle))
            .running,
        isTrue,
      );
      expect(find.byTooltip('Start'), findsOneWidget);
      expect(container.read(runTimeProvider), isNull);
      display(2, true);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Stop'), findsOneWidget);
      expect(container.read(runTimeProvider), isNull);
      final header = tester.widget<StatusCardHeader>(
        find.byType(StatusCardHeader),
      );
      final card = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_cardBounds),
      );
      card.debugResetMetrics();
      for (var seq = 3; seq < 13; seq++) {
        display(seq, true);
        await tester.pump();
        expect(
          tester.widget<StatusCardHeader>(find.byType(StatusCardHeader)),
          same(header),
        );
      }
      expect(card.debugSymmetricPaintCount, 0);
      expect(card.debugAsymmetricPaintCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
      display(13, false);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OutboundStartToggle>(find.byType(OutboundStartToggle))
            .running,
        isFalse,
      );
    },
  );

  for (final paused in [false, true]) {
    testWidgets(
      'classic card stops a disconnected service even when paused=$paused',
      (tester) async {
        container = containerWith();
        container.read(coreStatusProvider.notifier).value =
            CoreStatus.disconnected;
        container
            .read(androidServiceViewProvider.notifier)
            .display(
              ServiceObservation.fromSnapshot(1, {
                'seq': 1,
                'intent': 1,
                'wanted': true,
                'paused': paused,
                'settled': paused,
              }),
            );
        await pumpCard(tester);
        await tester.tap(find.byTooltip(paused ? 'Suspended…' : 'Stop'));
        await tester.pumpAndSettle();
        expect(action.requests, [false]);
      },
    );
  }

  group('without the exit address', () {
    testWidgets('names the profile and the mode and probes nothing', (
      tester,
    ) async {
      container = containerWith();
      await pumpCard(tester);

      expect(find.byType(RunTimeStatusContent), findsOneWidget);
      expect(find.byType(ExitStatusContent), findsNothing);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Rule'), findsOneWidget);
      expect(find.text('Not running'), findsOneWidget);
      expect(find.text('00:00:00'), findsOneWidget);
      expect(find.text('Organization'), findsNothing);
      expect(find.byType(DashboardChip), findsOneWidget);
      expect(ips, isNull);
    });

    for (final density in DashboardDensity.values) {
      testWidgets('fits the ${density.name} dashboard', (tester) async {
        container = containerWith(runTime: 8076000);
        await pumpCard(tester, density: density);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('02:14:36'), findsOneWidget);
        expect(find.byType(OutboundStartToggle), findsOneWidget);
        expect(find.byType(CookieBackdrop), findsOneWidget);
      });
    }

    testWidgets('counts the run time in the tone of a running tunnel', (
      tester,
    ) async {
      container = containerWith();
      await pumpCard(tester);
      final context = tester.element(find.byType(StatusCard));
      Color? figureColor(String text) =>
          tester.widget<Text>(find.text(text)).style!.color;
      expect(figureColor('00:00:00'), context.colorScheme.onSurfaceVariant);

      container.read(runTimeProvider.notifier).value = 61000;
      await tester.pumpAndSettle();
      expect(figureColor('00:01:01'), context.colorScheme.onSurface);
      expect(find.text('Running'), findsOneWidget);
    });

    testWidgets('switches the outbound mode from its menu', (tester) async {
      container = containerWith();
      await pumpCard(tester);
      expect(tester.widget<PopupAnchor>(find.byType(PopupAnchor)).bare, isTrue);

      await tester.tap(find.text('Rule'));
      await tester.pumpAndSettle();
      expect(find.text('Global'), findsOneWidget);
      await tester.tap(find.text('Direct'));
      await tester.pumpAndSettle();

      expect(container.read(patchClashConfigProvider).mode, Mode.direct);
      expect(find.text('Direct'), findsOneWidget);
      expect(find.text('Rule'), findsNothing);
    });

    testWidgets('opens the profiles to switch from its profile', (
      tester,
    ) async {
      container = containerWith();
      await pumpCard(tester);
      expect(find.byGlyph(AppGlyphs.picker), findsNWidgets(2));

      await tester.tap(find.text('Home'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ProfilesView), findsOneWidget);
    });

    testWidgets('without a profile offers to add one and no mode', (
      tester,
    ) async {
      container = containerWith(profiles: const []);
      await pumpCard(tester);

      expect(find.text('Add profile'), findsOneWidget);
      expect(find.text('Rule'), findsNothing);
      expect(find.byGlyph(AppGlyphs.picker), findsNothing);
      expect(tester.widget<PressRegion>(startButton()).onTap, isNotNull);
    });
  });

  group('a focused start button', () {
    for (final running in [false, true]) {
      testWidgets('rings itself in onSurface, '
          '${running ? 'running' : 'stopped'}', (tester) async {
        container = containerWith(runTime: running ? 1 : null);
        await pumpCard(tester);
        await tester.pumpAndSettle();
        final button = find.byType(OutboundStartToggle);
        BorderSide? ring() {
          final dynamic painter = tester
              .widget<CustomPaint>(
                find
                    .descendant(
                      of: button,
                      matching: find.byWidgetPredicate(
                        (widget) =>
                            widget is CustomPaint && widget.painter != null,
                      ),
                    )
                    .first,
              )
              .painter;
          return painter.ring as BorderSide?;
        }

        expect(ring(), isNull);

        final inside = find.descendant(
          of: button,
          matching: find.byType(GestureDetector),
        );
        Focus.of(tester.element(inside.first)).requestFocus();
        await tester.pumpAndSettle();

        final colorScheme = tester.element(button).colorScheme;
        expect(
          ring(),
          focusRingSide(
            colorScheme,
            standsOff: true,
          ).copyWith(color: colorScheme.onSurface),
        );
        expect(colorScheme.onSurface, isNot(colorScheme.primary));
      });
    }
  });
  group('the status settings', () {
    testWidgets('default to the classic style over the exit address', (
      tester,
    ) async {
      container = containerWith(exitAddress: true);
      await pumpCard(tester);

      expect(find.byType(ExitStatusContent), findsOneWidget);
      expect(find.byType(OutboundStartToggle), findsOneWidget);
      expect(find.byType(CookieBackdrop), findsOneWidget);
      expect(ips!.watched, [routedOutbound]);
      expect(const AppSettingProps().statusCardStyle, StatusCardStyle.classic);
      expect(const AppSettingProps().statusCardExitAddress, isTrue);
    });

    for (final exitAddress in [true, false]) {
      testWidgets('stand the classic card equally tall with the exit address '
          '${exitAddress ? 'on' : 'off'}', (tester) async {
        container = containerWith(exitAddress: exitAddress, runTime: 1);
        await pumpCard(tester);
        await tester.pump(const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(StatusCard)).height, 188);
        expect(find.byType(OutboundStartToggle), findsOneWidget);
        expect(find.byType(CookieBackdrop), findsOneWidget);
        expect(ips?.watched ?? const [], [if (exitAddress) routedOutbound]);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    Future<void> pumpDashboard(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      container.read(viewSizeProvider.notifier).value = size;
      globalState.container = container;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(
            locale: const Locale('en'),
            child: DashboardView(
              platform: size.width > 1000
                  ? SupportPlatform.MacOS
                  : SupportPlatform.Android,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    for (final (layout, size) in const [
      ('the phone', Size(412, 1400)),
      ('the wide grid', Size(1220, 900)),
    ]) {
      testWidgets('open from the badge while $layout is edited', (
        tester,
      ) async {
        container = containerWith();
        await pumpDashboard(tester, size);
        expect(find.byType(StatusSettingsBadge), findsNothing);

        await tester.tap(find.byTooltip('Edit'));
        await settle(tester);
        await tester.tap(find.byTooltip('Status card settings'));
        await settle(tester);
        expect(find.byType(StatusSettingsSheet), findsOneWidget);
        expect(find.bySemanticsLabel('Bloom'), findsNothing);

        expect(find.byType(ExitStatusPreview), findsNothing);
        await tester.tap(find.text('Exit IP check'));
        await settle(tester);
        expect(
          container.read(appSettingProvider).statusCardExitAddress,
          isTrue,
        );
        expect(find.byType(ExitStatusPreview), findsOneWidget);
        expect(ips!.watched, [routedOutbound]);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  });
}
