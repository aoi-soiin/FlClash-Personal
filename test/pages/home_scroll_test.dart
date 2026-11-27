import 'package:flutter/widgets.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/pages/home.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets(
    'phone headers and dock hide together, recover on up/top/tab without swipe navigation',
    (tester) async {
      tester.view.physicalSize = const Size(430, 750);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget page(String title) => Scaffold(
        title: title,
        body: ListView(
          children: [
            for (var i = 0; i < 50; i++)
              SizedBox(height: 60, child: Text('$title $i')),
          ],
        ),
      );
      final container = ProviderContainer(
        overrides: [
          viewSizeProvider.overrideWithBuild((_, _) => const Size(430, 750)),
          navigationItemsStateProvider.overrideWithValue(
            NavigationItemsState(
              value: [
                NavigationItem(
                  glyph: AppGlyphs.dashboard,
                  label: PageLabel.dashboard,
                  builder: (_) => page('Scroll dashboard'),
                ),
                NavigationItem(
                  glyph: AppGlyphs.tools,
                  label: PageLabel.tools,
                  builder: (_) => page('Scroll tools'),
                ),
              ],
            ),
          ),
        ],
      );
      globalState.container = container;
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: HomePage()),
        ),
      );
      await tester.pump();
      final chrome = tester
          .widget<ScrollChromeScope>(find.byType(ScrollChromeScope))
          .controller;
      expect(chrome.value, isTrue);
      final list = find.byType(ListView).first;
      await tester.drag(list, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 400));
      expect(chrome.value, isFalse);
      expect(find.byType(ScrollChromeTransition), findsNWidgets(2));
      for (final transition in tester.widgetList<ScrollChromeTransition>(
        find.byType(ScrollChromeTransition),
      )) {
        expect(transition.controller, same(chrome));
      }
      await tester.drag(list, const Offset(0, 120));
      await tester.pump(const Duration(milliseconds: 400));
      expect(chrome.value, isTrue);
      await tester.drag(list, const Offset(0, -200));
      await tester.pump(const Duration(milliseconds: 400));
      expect(chrome.value, isFalse);
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      scroll.position.jumpTo(0);
      await tester.pump(const Duration(milliseconds: 400));
      expect(chrome.value, isTrue);
      chrome.value = false;
      container.read(currentPageLabelProvider.notifier).toPage(PageLabel.tools);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(chrome.value, isTrue);
      expect(find.text('Scroll tools'), findsOneWidget);
      expect(
        tester.widget<PageView>(find.byType(PageView)).physics,
        isA<NeverScrollableScrollPhysics>(),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
