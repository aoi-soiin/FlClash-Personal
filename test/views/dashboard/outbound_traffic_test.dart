import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/views/dashboard/widgets/outbound_traffic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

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
}
