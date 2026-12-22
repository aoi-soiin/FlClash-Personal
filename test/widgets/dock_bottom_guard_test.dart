import 'package:fl_clash/ui/compact_navigation_dock.dart';
import 'package:fl_clash/ui/glass_navigation_dock.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

const _destinations = [
  NavigationDockDestination(glyph: AppGlyphs.dashboard, label: 'Dashboard'),
  NavigationDockDestination(glyph: AppGlyphs.proxies, label: 'Proxies'),
  NavigationDockDestination(glyph: AppGlyphs.profiles, label: 'Profiles'),
  NavigationDockDestination(glyph: AppGlyphs.tools, label: 'Tools'),
];

void main() {
  testWidgets(
    'absorbs taps in the bottom gap below GlassNavigationDock while keeping hit slop',
    (tester) async {
      const size = Size(400, 800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 28);
      addTearDown(tester.view.reset);

      var backgroundTaps = 0;
      var selected = 0;
      final chrome = ScrollChromeController();
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        TestApp(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => backgroundTaps++,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ScrollChromeTransition(
                  controller: chrome,
                  offset: const Offset(0, 0.65),
                  shrink: true,
                  child: GlassNavigationDock(
                    destinations: _destinations,
                    selectedIndex: selected,
                    onSelected: (index) => selected = index,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = tester.getRect(find.byType(GlassNavigationBar));

      // Tap deep inside the bottom gap below the floating pill: must neither
      // switch tabs nor fall through to the underlying page.
      await tester.tapAt(Offset(bar.center.dx, bar.bottom + 18));
      await tester.pumpAndSettle();
      expect(backgroundTaps, 0);
      expect(selected, 0);

      // Tap in the bottom corner gap under the pill's rounded edge.
      await tester.tapAt(Offset(10, bar.bottom + 18));
      await tester.pumpAndSettle();
      expect(backgroundTaps, 0);

      // Tap within the 8 dp bottom hit slop still reaches the dock.
      await tester.tapAt(Offset(bar.right - 30, bar.bottom + 5));
      await tester.pumpAndSettle();
      expect(selected, 3);
      expect(backgroundTaps, 0);

      // Once hidden by scroll chrome, the bottom strip becomes tappable again.
      chrome.value = false;
      await tester.pumpAndSettle();
      await tester.tapAt(Offset(bar.center.dx, bar.bottom + 18));
      await tester.pumpAndSettle();
      expect(backgroundTaps, 1);
    },
  );

  testWidgets(
    'collapsed CompactNavigationDock guards only its own bottom gap',
    (tester) async {
      const size = Size(400, 800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 28);
      addTearDown(tester.view.reset);

      var backgroundTaps = 0;
      final chrome = ScrollChromeController()..value = false;
      addTearDown(chrome.dispose);

      await tester.pumpWidget(
        TestApp(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => backgroundTaps++,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: CompactNavigationDock(
                  controller: chrome,
                  onRight: true,
                  destinations: _destinations,
                  selectedIndex: 0,
                  expandLabel: 'Expand',
                  onSelected: (_) {},
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final capsule = tester.getRect(
        find.byKey(const ValueKey('capsule-morph-surface')),
      );

      // Gap directly underneath the collapsed capsule absorbs accidental taps.
      await tester.tapAt(Offset(capsule.center.dx, size.height - 6));
      await tester.pumpAndSettle();
      expect(backgroundTaps, 0);

      // Free bottom area away from the collapsed capsule remains interactive.
      await tester.tapAt(Offset(40, size.height - 6));
      await tester.pumpAndSettle();
      expect(backgroundTaps, 1);
    },
  );
}
