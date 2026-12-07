import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Context extends Fake implements BuildContext {}

final _context = _Context();

FixedScrollMetrics metrics(
  double offset, {
  AxisDirection direction = AxisDirection.down,
}) => FixedScrollMetrics(
  minScrollExtent: 0,
  maxScrollExtent: 1000,
  pixels: offset,
  viewportDimension: 500,
  axisDirection: direction,
  devicePixelRatio: 1,
);

void main() {
  test('down hides, up reveals, top and page reset always reveal', () {
    final chrome = ScrollChromeController();
    addTearDown(chrome.dispose);
    chrome.handleScroll(
      ScrollStartNotification(
        metrics: metrics(50),
        context: _context,
        dragDetails: DragStartDetails(),
      ),
    );
    chrome.handleScroll(
      ScrollUpdateNotification(
        metrics: metrics(90),
        context: _context,
        scrollDelta: 40,
      ),
    );
    expect(chrome.value, isFalse);
    chrome.handleScroll(
      ScrollUpdateNotification(
        metrics: metrics(75),
        context: _context,
        scrollDelta: -15,
      ),
    );
    expect(chrome.value, isTrue);
    chrome.handleScroll(
      ScrollUpdateNotification(
        metrics: metrics(125),
        context: _context,
        scrollDelta: 50,
      ),
    );
    expect(chrome.value, isFalse);
    chrome.handleScroll(
      ScrollUpdateNotification(
        metrics: metrics(0),
        context: _context,
        scrollDelta: -125,
      ),
    );
    expect(chrome.value, isTrue);
    chrome.value = false;
    chrome.show();
    expect(chrome.value, isTrue);
  });

  test('horizontal and programmatic scrolls do not hide controls', () {
    final chrome = ScrollChromeController();
    addTearDown(chrome.dispose);
    chrome.handleScroll(
      ScrollStartNotification(
        metrics: metrics(50, direction: AxisDirection.right),
        context: _context,
        dragDetails: DragStartDetails(),
      ),
    );
    chrome.handleScroll(
      ScrollUpdateNotification(
        metrics: metrics(90, direction: AxisDirection.right),
        context: _context,
        scrollDelta: 40,
      ),
    );
    expect(chrome.value, isTrue);
    chrome.handleScroll(
      ScrollUpdateNotification(
        metrics: metrics(100),
        context: _context,
        scrollDelta: 50,
      ),
    );
    expect(chrome.value, isTrue);
  });

  testWidgets(
    'hiding excludes taps and semantics, reduced motion jumps to final state',
    (tester) async {
      final chrome = ScrollChromeController();
      addTearDown(chrome.dispose);
      var taps = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: ScrollChromeTransition(
              controller: chrome,
              offset: const Offset(0, 1),
              child: GestureDetector(
                onTap: () => taps++,
                child: const SizedBox(width: 100, height: 50),
              ),
            ),
          ),
        ),
      );
      chrome.value = false;
      await tester.pump();
      expect(
        tester.widget<IgnorePointer>(find.byType(IgnorePointer)).ignoring,
        isTrue,
      );
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0,
      );
      expect(taps, 0);
      chrome.show();
      await tester.pump();
      expect(
        tester.widget<IgnorePointer>(find.byType(IgnorePointer)).ignoring,
        isFalse,
      );
    },
  );
  testWidgets('dock contracts before leaving and reverses cleanly', (
    tester,
  ) async {
    final chrome = ScrollChromeController();
    addTearDown(chrome.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Center(
            child: ScrollChromeTransition(
              controller: chrome,
              offset: const Offset(0, .65),
              shrink: true,
              child: const SizedBox(width: 300, height: 70),
            ),
          ),
        ),
      ),
    );
    chrome.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final scale = tester
        .widget<Transform>(find.byType(Transform))
        .transform
        .storage[0];
    final movement = tester
        .widget<FractionalTranslation>(find.byType(FractionalTranslation))
        .translation
        .dy;
    expect(scale, inExclusiveRange(.78, 1));
    expect(movement, lessThan(.01));
    chrome.show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester.widget<Transform>(find.byType(Transform)).transform.storage[0],
      closeTo(1, .001),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reversing dock hide mid-flight keeps continuous motion without '
      'jumping', (tester) async {
    final chrome = ScrollChromeController();
    addTearDown(chrome.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Center(
            child: ScrollChromeTransition(
              controller: chrome,
              offset: const Offset(0, .65),
              shrink: true,
              child: const SizedBox(width: 300, height: 70),
            ),
          ),
        ),
      ),
    );
    chrome.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final beforeDy = tester
        .widget<FractionalTranslation>(find.byType(FractionalTranslation))
        .translation
        .dy;

    chrome.show();
    await tester.pump();
    final afterDy = tester
        .widget<FractionalTranslation>(find.byType(FractionalTranslation))
        .translation
        .dy;
    expect(afterDy, closeTo(beforeDy, 0.01));

    await tester.pumpAndSettle();
    expect(
      tester.widget<Transform>(find.byType(Transform)).transform.storage[0],
      closeTo(1, .001),
    );
    expect(
      tester
          .widget<FractionalTranslation>(find.byType(FractionalTranslation))
          .translation
          .dy,
      closeTo(0, .001),
    );
  });
}
