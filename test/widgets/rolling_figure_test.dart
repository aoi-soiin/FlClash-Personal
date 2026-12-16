import 'package:fl_clash/widgets/rolling_figure.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

Future<void> _pumpFigure(
  WidgetTester tester, {
  required int value,
  required String label,
  bool disableAnimations = false,
  bool wrapIntrinsicHeight = false,
}) async {
  Widget body = Builder(
    builder: (context) => RollingFigure(
      value: value,
      label: label,
      style: AppTextStyle.title1.of(context, emphasized: true).toTabular,
      unitStyle: AppTextStyle.footnote.of(context),
    ),
  );
  if (wrapIntrinsicHeight) {
    body = IntrinsicHeight(child: Center(child: body));
  } else {
    body = Center(child: body);
  }
  await tester.pumpWidget(
    TestApp(
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: body,
      ),
    ),
  );
}

void main() {
  test('anchors decimal point, shared digits and unit suffix with stagger', () {
    final early = RollingFigure.debugSample(
      from: '41.4 MB',
      to: '15.31 GB',
      elapsedMs: 60,
    );
    expect(
      early.map((slot) => (slot.before, slot.after, slot.changed)).toList(),
      [
        ('4', '1', true),
        ('1', '5', true),
        ('.', '.', false),
        ('4', '3', true),
        ('', '1', true),
        (' ', ' ', false),
        ('M', 'G', true),
        ('B', 'B', false),
      ],
    );
    expect(early[0].outDy, greaterThan(0));
    expect(early[0].outBlur, greaterThan(0));
    expect(early[6].outDy, 0);
    expect(early[6].inOpacity, 0);

    final shared = RollingFigure.debugSample(
      from: '24.9 MB',
      to: '13.92 GB',
      elapsedMs: 120,
    );
    expect(shared[2].changed, isFalse);
    expect(shared[3].changed, isFalse);
    expect(shared[7].changed, isFalse);
  });

  test('rolls uniformly top-down with elastic spring overshoot landing', () {
    for (final (from, to) in [
      ('41.4 MB', '15.31 GB'),
      ('15.31 GB', '41.4 MB'),
    ]) {
      final mid = RollingFigure.debugSample(from: from, to: to, elapsedMs: 110);
      expect(mid.first.outDy, greaterThan(0));
      expect(mid.first.inDy, lessThan(0));
      expect(mid.first.inBlur, greaterThan(0));

      final peak = RollingFigure.debugSample(
        from: from,
        to: to,
        elapsedMs: 275,
      );
      expect(peak.first.inDy, greaterThan(0));
      expect(peak.first.inScale, greaterThan(1.0));
      expect(peak.first.inBlur, 0);
      expect(peak.first.inOpacity, 1);

      final settled = RollingFigure.debugSample(
        from: from,
        to: to,
        elapsedMs: 580,
      );
      expect(settled.first.inDy.abs(), lessThan(0.01));
      expect((settled.first.inScale - 1.0).abs(), lessThan(0.01));
      expect(settled.first.outOpacity, 0);
    }
  });

  testWidgets(
    'animates with zero per-frame widget rebuilds and zero ImageFiltered layers',
    (tester) async {
      await _pumpFigure(tester, value: 41400, label: '41.4 MB');
      await tester.pumpAndSettle();

      await _pumpFigure(tester, value: 15310000, label: '15.31 GB');
      await tester.pump(const Duration(milliseconds: 16));

      expect(find.byType(ImageFiltered), findsNothing);
      expect(find.byType(ClipRect), findsNothing);
      expect(find.bySemanticsLabel('15.31 GB'), findsOneWidget);

      var midFrameRebuilds = 0;
      final previousCallback = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        midFrameRebuilds++;
        previousCallback?.call(element, builtOnce);
      };
      try {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      } finally {
        debugOnRebuildDirtyWidget = previousCallback;
      }
      expect(midFrameRebuilds, 0);

      await tester.pumpAndSettle();
      expect(find.text('15.31 GB'), findsOneWidget);
    },
  );

  testWidgets('smoothly glides width and works inside IntrinsicHeight', (
    tester,
  ) async {
    await _pumpFigure(
      tester,
      value: 0,
      label: '0 B',
      wrapIntrinsicHeight: true,
    );
    await tester.pumpAndSettle();
    final compactWidth = tester.getSize(find.byType(RollingFigure)).width;

    await _pumpFigure(
      tester,
      value: 41400,
      label: '41.4 MB',
      wrapIntrinsicHeight: true,
    );
    await tester.pump(const Duration(milliseconds: 120));
    final midWidth = tester.getSize(find.byType(RollingFigure)).width;
    await tester.pumpAndSettle();
    final fullWidth = tester.getSize(find.byType(RollingFigure)).width;

    expect(midWidth, greaterThan(compactWidth));
    expect(midWidth, lessThan(fullWidth));
  });

  testWidgets('handles rapid updates and disabled animations cleanly', (
    tester,
  ) async {
    await _pumpFigure(tester, value: 1024, label: '1 KB');
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 1048576, label: '1 MB');
    await tester.pump(const Duration(milliseconds: 30));
    await _pumpFigure(tester, value: 1024, label: '1 KB');
    await tester.pump();
    expect(find.text('1 KB'), findsOneWidget);

    await _pumpFigure(
      tester,
      value: 4096,
      label: '4 KB',
      disableAnimations: true,
    );
    expect(find.text('4 KB'), findsOneWidget);
  });

  test('live cadence settles within 300 ms and anchors shared colons', () {
    final mid = RollingFigure.debugSample(
      from: '00:07:59',
      to: '00:08:00',
      elapsedMs: 70,
      cadence: RollingFigureCadence.live,
    );
    expect(mid.where((slot) => slot.changed).map((slot) => slot.after), [
      '8',
      '0',
      '0',
    ]);
    expect(mid.firstWhere((slot) => slot.after == ':').changed, isFalse);

    final settled = RollingFigure.debugSample(
      from: '00:07:59',
      to: '00:08:00',
      elapsedMs: RollingFigureCadence.live.totalMs,
      cadence: RollingFigureCadence.live,
    );
    for (final slot in settled) {
      expect(slot.inDy.abs(), lessThan(0.01));
      expect((slot.inScale - 1.0).abs(), lessThan(0.01));
      expect(slot.outOpacity, 0);
    }
  });
}
