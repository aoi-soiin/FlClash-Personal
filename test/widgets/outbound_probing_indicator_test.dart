import 'package:fl_clash/widgets/outbound_probing_indicator.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) => PrismApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Center(child: child),
  ),
);

void main() {
  testWidgets('OutboundGhostScan runs only while active and settles on stop', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const OutboundGhostScan(active: true, child: Text('153.122.84.21')),
      ),
    );
    expect(find.text('153.122.84.21'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(
      _wrap(
        const OutboundGhostScan(active: false, child: Text('153.122.84.21')),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OutboundGhostScan respects reduced motion for text and chips', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutboundGhostScan(active: true, child: Text('153.122.84.21')),
            OutboundGhostScan(active: true, dim: true, child: Text('Home')),
          ],
        ),
        disableAnimations: true,
      ),
    );
    expect(find.text('153.122.84.21'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'OutboundSignalDots and OutboundProbingChips respect reduced motion',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutboundSignalDots(height: 24, segmented: true),
              OutboundSignalDots(height: 20, segmented: false),
              OutboundProbingChips(height: 24),
            ],
          ),
        ),
      );
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(
        _wrap(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutboundSignalDots(height: 24, segmented: true),
              OutboundSignalDots(height: 20, segmented: false),
              OutboundProbingChips(height: 24),
            ],
          ),
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
