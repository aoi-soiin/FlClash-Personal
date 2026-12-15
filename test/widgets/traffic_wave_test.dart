import 'package:fl_clash/ui/traffic_wave.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'new samples move the existing waveform left instead of morphing every point',
    (tester) async {
      var values = <double>[0, 0, 10000, 80000, 20000, 0];
      var revision = 6;
      Future<void> show({bool reduce = false}) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: SizedBox(
              width: 360,
              height: 180,
              child: TrafficWaveChart(
                upload: values,
                download: values,
                revision: revision,
              ),
            ),
          ),
        ),
      );
      double position() =>
          (tester.widget<CustomPaint>(find.byType(CustomPaint)).painter
                      as dynamic)
                  .position
              as double;
      await show();
      values = [...values, 0];
      revision++;
      await show();
      expect(position(), closeTo(0, .001));
      await tester.pump(const Duration(milliseconds: 500));
      expect(position(), closeTo(.5, .02));
      await tester.pump(const Duration(milliseconds: 500));
      expect(position(), closeTo(1, .001));
      await tester.pump(const Duration(seconds: 2));
      expect(position(), closeTo(1, .001));
      values = [...values, 40000];
      revision++;
      await show(reduce: true);
      await tester.pump();
      expect(position(), closeTo(1, .001));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'offscreen and background samples settle without accumulating a catch-up jump',
    (tester) async {
      var revision = 1;
      var enabled = false;
      Future<void> show() => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: TickerMode(
              enabled: enabled,
              child: SizedBox(
                width: 360,
                height: 180,
                child: TrafficWaveChart(
                  upload: [0, 80000, 0],
                  download: [0, 80000, 0],
                  revision: revision,
                ),
              ),
            ),
          ),
        ),
      );
      await show();
      for (var i = 0; i < 20; i++) {
        revision++;
        await show();
      }
      enabled = true;
      await show();
      final painter =
          tester.widget<CustomPaint>(find.byType(CustomPaint)).painter
              as dynamic;
      expect(painter.position, closeTo(1, .001));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      revision++;
      await show();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(
        (tester.widget<CustomPaint>(find.byType(CustomPaint)).painter
                as dynamic)
            .position,
        closeTo(1, .001),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'idle and sub-threshold traffic samples settle immediately without ticking',
    (tester) async {
      var values = <double>[0, 0, 0, 0];
      var revision = 4;
      Future<void> show({Color? fadeColor}) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: SizedBox(
              width: 360,
              height: 180,
              child: TrafficWaveChart(
                upload: values,
                download: values,
                revision: revision,
                fadeColor: fadeColor,
              ),
            ),
          ),
        ),
      );
      double position() =>
          (tester.widget<CustomPaint>(find.byType(CustomPaint)).painter
                      as dynamic)
                  .position
              as double;
      await show(fadeColor: const Color(0xff1c1e22));
      values = [...values, 0];
      revision++;
      await show(fadeColor: const Color(0xff1c1e22));
      expect(position(), closeTo(1, .001));
      expect(tester.binding.hasScheduledFrame, isFalse);

      values = [...values, 16];
      revision++;
      await show(fadeColor: const Color(0xfffafafa));
      expect(position(), closeTo(1, .001));
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
