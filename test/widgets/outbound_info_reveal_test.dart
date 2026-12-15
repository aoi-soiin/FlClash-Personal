import 'package:flutter/widgets.dart';
import 'package:fl_clash/widgets/outbound_info_reveal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

Widget _app(String value, {bool enabled = true, bool reducedMotion = false}) =>
    PrismApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reducedMotion),
        child: Center(
          child: SizedBox(
            width: 160,
            height: 40,
            child: OutboundInfoReveal(
              identity: value,
              enabled: enabled,
              child: Text(value),
            ),
          ),
        ),
      ),
    );

double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.descendant(
        of: find.byType(OutboundInfoReveal),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

void main() {
  testWidgets('new data fades in without retaining the old result', (
    tester,
  ) async {
    await tester.pumpWidget(_app('old IP'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app('new IP'));
    expect(find.text('old IP'), findsNothing);
    expect(find.text('new IP'), findsOneWidget);
    expect(_opacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 110));
    expect(_opacity(tester), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 110));
    expect(_opacity(tester), 1);
    expect(
      tester.getSize(find.byType(OutboundInfoReveal)),
      const Size(160, 40),
    );
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('ordinary rebuilds do not replay the entrance', (tester) async {
    await tester.pumpWidget(_app('same IP'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app('same IP'));
    expect(_opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('rapid changes discard intermediate data', (tester) async {
    await tester.pumpWidget(_app('first'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(_app('second'));
    await tester.pumpWidget(_app('third'));
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('third'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion bypasses the animation', (tester) async {
    await tester.pumpWidget(_app('IP', reducedMotion: true));
    expect(find.byType(Opacity), findsNothing);
    expect(find.text('IP'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('disabled reveal preserves the original rendering', (
    tester,
  ) async {
    await tester.pumpWidget(_app('desktop', enabled: false));
    expect(find.byType(Opacity), findsNothing);
    expect(find.text('desktop'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
