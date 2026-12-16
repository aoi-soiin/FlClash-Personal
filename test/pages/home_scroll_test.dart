import 'package:flutter/widgets.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/pages/home.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/compact_navigation_dock.dart';
import 'package:fl_clash/ui/glass_navigation_dock.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets(
    'capsule uses the original tab bar and folds to either side, while fixed stays visible',
    (tester) async {
      tester.view.physicalSize = const Size(430, 750);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget page(String title) => Scaffold(
        title: title,
        primaryAction: IconButtonData(
          glyph: AppGlyphs.edit,
          tooltip: '$title edit',
          onPressed: () {},
        ),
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
          child: const TestApp(
            liquidGlass: LiquidGlassQuality.standard,
            child: HomePage(),
          ),
        ),
      );
      await tester.pump();
      final chrome = tester
          .widget<ScrollChromeScope>(find.byType(ScrollChromeScope))
          .controller;
      expect(chrome.value, isTrue);
      final list = find.byType(ListView).first;
      final capsule = find.byTooltip('Expand bottom navigation');
      await tester.drag(list, const Offset(0, -160));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));
      expect(chrome.value, isFalse);
      expect(capsule, findsNothing);

      container
          .read(appSettingProvider.notifier)
          .update((setting) => setting.copyWith(capsuleNavigationBar: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));
      expect(chrome.value, isTrue);
      final originalDock = find.descendant(
        of: find.byType(CompactNavigationDock),
        matching: find.byType(GlassNavigationBar),
      );
      final pane = find.byKey(const ValueKey('capsule-morph-surface'));
      expect(originalDock.hitTestable(), findsOneWidget);
      expect(pane, findsNothing);
      final expanded = tester.getRect(originalDock);
      await tester.drag(list, const Offset(0, -300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 195));
      expect(pane, findsOneWidget);
      final halfway = tester.getRect(pane);
      expect(halfway.width, lessThan(expanded.width));
      expect(halfway.width, greaterThan(48));
      expect(halfway.right, greaterThanOrEqualTo(expanded.right));
      await tester.pump(const Duration(milliseconds: 520));
      expect(tester.getSize(pane), const Size.square(48));
      expect(chrome.value, isFalse);
      expect(capsule, findsOneWidget);
      expect(tester.getSize(capsule), const Size.square(48));
      expect(tester.getCenter(capsule).dx, greaterThan(430 * .75));
      expect(find.text('Scroll dashboard').hitTestable(), findsOneWidget);
      expect(
        find.byTooltip('Scroll dashboard edit').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(capsule);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 760));
      expect(chrome.value, isTrue);
      expect(capsule, findsNothing);
      await tester.drag(list, const Offset(0, -180));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 760));
      expect(chrome.value, isFalse);
      await tester.drag(list, const Offset(0, 120));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 760));
      expect(chrome.value, isTrue);
      await tester.drag(list, const Offset(0, -200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 760));
      expect(chrome.value, isFalse);
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      scroll.position.jumpTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 760));
      expect(chrome.value, isTrue);
      container
          .read(appSettingProvider.notifier)
          .update(
            (setting) => setting.copyWith(capsuleNavigationOnRight: false),
          );
      await tester.pump();
      final leftExpanded = tester.getRect(originalDock);
      await tester.drag(list, const Offset(0, -240));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 195));
      final leftHalfway = tester.getRect(pane);
      expect(leftHalfway.left, lessThanOrEqualTo(leftExpanded.left));
      expect(leftHalfway.width, lessThan(leftExpanded.width));
      await tester.pump(const Duration(milliseconds: 520));
      expect(tester.getSize(pane), const Size.square(48));
      expect(tester.getCenter(capsule).dx, lessThan(430 * .25));
      await tester.tap(capsule);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 760));
      expect(originalDock.hitTestable(), findsOneWidget);
      final toolsTab = find
          .descendant(of: originalDock, matching: find.text('Tools'))
          .hitTestable();
      await tester.tap(toolsTab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(container.read(currentPageLabelProvider), PageLabel.tools);
      expect(chrome.value, isTrue);
      expect(find.text('Scroll tools'), findsOneWidget);
      expect(
        tester.widget<PageView>(find.byType(PageView)).physics,
        isA<NeverScrollableScrollPhysics>(),
      );
      container
          .read(appSettingProvider.notifier)
          .update(
            (setting) => setting.copyWith(
              floatingNavigationBar: false,
              capsuleNavigationBar: false,
            ),
          );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));
      final fixed = find.byType(NavigationBar).hitTestable();
      final fixedRect = tester.getRect(fixed);
      await tester.drag(find.byType(ListView).last, const Offset(0, -250));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));
      expect(tester.getRect(fixed), fixedRect);
      expect(capsule, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
