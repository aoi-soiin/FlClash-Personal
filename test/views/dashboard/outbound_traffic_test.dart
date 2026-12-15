import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/widgets/outbound_mode.dart';
import 'package:fl_clash/views/dashboard/widgets/outbound_traffic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

void main() {
  testWidgets(
    'compact traffic renders at narrow widths with large text and stops at zero',
    (tester) async {
      const samples = [
        Traffic(up: 1024, down: 2048),
        Traffic(up: 4096, down: 8192),
      ];
      Future<void> show({bool running = true, bool suspended = false}) =>
          tester.pumpWidget(
            TestApp(
              wrapInProviderScope: true,
              child: Scaffold(
                title: 'Test',
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 320,
                    child: MediaQuery.withClampedTextScaling(
                      minScaleFactor: 1.5,
                      maxScaleFactor: 1.5,
                      child: OutboundTrafficCard(
                        samples: samples,
                        total: const Traffic(up: 1048576, down: 2097152),
                        running: running,
                        suspended: suspended,
                        modeButtons: const SizedBox(height: 52),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
      await show();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Outbound'), findsOneWidget);
      expect(find.text('Upload'), findsNothing);
      expect(find.text('Download'), findsNothing);
      expect(find.textContaining('Total'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await show(suspended: true);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.descendant(
                of: find.byType(OutboundTrafficCard),
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .opacity,
        0,
      );
      final figures = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(OutboundTrafficCard),
              matching: find.byType(Text),
            ),
          )
          .where((text) => text.textSpan != null);
      expect(
        figures.every((text) => text.textSpan!.toPlainText().startsWith('0 ')),
        isTrue,
      );
      await show(running: false);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'traffic mode card isolates slider rebuilds from traffic ticks and toggles lens on demand',
    (tester) async {
      final container = ProviderContainer(
        overrides: [profilesProvider.overrideWith(TestProfiles.new)],
      );
      addTearDown(container.dispose);
      globalState.container = container;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(
            liquidGlass: LiquidGlassQuality.ultra,
            child: Scaffold(
              title: 'Test',
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 360,
                  child: OutboundModeCard(useTrafficLayout: true),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sliderFinder = find.byType(GlassSegmentedSlider<Mode>);
      expect(sliderFinder, findsOneWidget);
      expect(find.byType(LiquidGlass), findsNothing);

      final before = tester.widget<GlassSegmentedSlider<Mode>>(sliderFinder);
      for (var i = 1; i <= 5; i++) {
        container
            .read(trafficsProvider.notifier)
            .addTraffic(Traffic(up: i * 4096, down: i * 8192));
        container.read(totalTrafficProvider.notifier).value = Traffic(
          up: i * 10240,
          down: i * 20480,
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      final after = tester.widget<GlassSegmentedSlider<Mode>>(sliderFinder);
      expect(identical(before, after), isTrue);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text(Mode.rule.label)),
      );
      await gesture.moveTo(tester.getCenter(find.text(Mode.direct.label)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byType(LiquidGlass), findsNWidgets(2));

      await gesture.up();
      await tester.pumpAndSettle();

      expect(container.read(patchClashConfigProvider).mode, Mode.direct);
      expect(find.byType(LiquidGlass), findsNothing);
    },
  );
}
