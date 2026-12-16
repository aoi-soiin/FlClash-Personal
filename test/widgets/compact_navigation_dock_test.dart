import 'package:fl_clash/ui/compact_navigation_dock.dart';
import 'package:fl_clash/ui/glass_navigation_dock.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets(
    'four-tab morph surface matches resting NavigationDock glyph and label '
    'positions within subpixel precision before handoff',
    (tester) async {
      tester.view.physicalSize = const Size(392, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final chrome = ScrollChromeController();
      addTearDown(chrome.dispose);

      const destinations = [
        NavigationDockDestination(
          glyph: AppGlyphs.dashboard,
          label: 'Dashboard',
        ),
        NavigationDockDestination(glyph: AppGlyphs.proxies, label: 'Proxies'),
        NavigationDockDestination(glyph: AppGlyphs.profiles, label: 'Profiles'),
        NavigationDockDestination(glyph: AppGlyphs.tools, label: 'Tools'),
      ];

      await tester.pumpWidget(
        TestApp(
          liquidGlass: LiquidGlassQuality.ultra,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: CompactNavigationDock(
              controller: chrome,
              onRight: false,
              destinations: destinations,
              selectedIndex: 3,
              expandLabel: 'Expand',
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      final restDock = find.byType(GlassNavigationDock);
      expect(restDock, findsOneWidget);
      final restGlyphRects = [
        for (final dest in destinations)
          tester.getRect(
            find.descendant(
              of: restDock,
              matching: find.byWidgetPredicate(
                (w) => w is GlyphIcon && w.glyph == dest.glyph,
              ),
            ),
          ),
      ];
      final restLabelRects = [
        for (final dest in destinations)
          tester.getRect(
            find.descendant(of: restDock, matching: find.text(dest.label)),
          ),
      ];

      chrome.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(
        find.byKey(const ValueKey('capsule-morph-surface')),
        findsOneWidget,
      );

      chrome.show();
      await tester.pump();
      // Right as the spring lands near t=0 while morph surface is still active.
      await tester.pump(const Duration(milliseconds: 560));

      final morph = find.byKey(const ValueKey('capsule-morph-surface'));
      expect(morph, findsOneWidget);

      for (var i = 0; i < destinations.length; i++) {
        final dest = destinations[i];
        final morphGlyph = tester.getRect(
          find.descendant(
            of: morph,
            matching: find.byWidgetPredicate(
              (w) => w is GlyphIcon && w.glyph == dest.glyph,
            ),
          ),
        );
        final morphLabel = tester.getRect(
          find.descendant(of: morph, matching: find.text(dest.label)),
        );
        expect(
          (morphGlyph.center - restGlyphRects[i].center).distance,
          lessThan(1.0),
          reason:
              'glyph ${dest.label}: morph=${morphGlyph.center} rest=${restGlyphRects[i].center}',
        );
        expect(
          (morphLabel.center - restLabelRects[i].center).distance,
          lessThan(1.0),
          reason:
              'label ${dest.label}: morph=${morphLabel.center} rest=${restLabelRects[i].center}',
        );
      }

      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('capsule-morph-surface')), findsNothing);
    },
  );

  for (final config in const [
    (onRight: false, selectedIndex: 0, label: 'left-anchored first tab'),
    (onRight: true, selectedIndex: 3, label: 'right-anchored last tab'),
  ]) {
    testWidgets(
      'selected tab near bubble stays bounded without boomerang (${config.label})',
      (tester) async {
        tester.view.physicalSize = const Size(392, 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final chrome = ScrollChromeController();
        addTearDown(chrome.dispose);

        const destinations = [
          NavigationDockDestination(
            glyph: AppGlyphs.dashboard,
            label: 'Dashboard',
          ),
          NavigationDockDestination(glyph: AppGlyphs.proxies, label: 'Proxies'),
          NavigationDockDestination(
            glyph: AppGlyphs.profiles,
            label: 'Profiles',
          ),
          NavigationDockDestination(glyph: AppGlyphs.tools, label: 'Tools'),
        ];

        await tester.pumpWidget(
          TestApp(
            liquidGlass: LiquidGlassQuality.ultra,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: CompactNavigationDock(
                controller: chrome,
                onRight: config.onRight,
                destinations: destinations,
                selectedIndex: config.selectedIndex,
                expandLabel: 'Expand',
                onSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();

        final selectedGlyph = destinations[config.selectedIndex].glyph;
        final restCenter = tester.getCenter(
          find.descendant(
            of: find.byType(GlassNavigationDock),
            matching: find.byWidgetPredicate(
              (w) => w is GlyphIcon && w.glyph == selectedGlyph,
            ),
          ),
        );

        final morph = find.byKey(const ValueKey('capsule-morph-surface'));
        Finder selectedInMorph() => find.descendant(
          of: morph,
          matching: find.byWidgetPredicate(
            (w) => w is GlyphIcon && w.glyph == selectedGlyph,
          ),
        );

        chrome.value = false;
        await tester.pump();
        final collapseSamples = <double>[];
        for (var elapsed = 0; elapsed < 760; elapsed += 40) {
          await tester.pump(const Duration(milliseconds: 40));
          collapseSamples.add(tester.getCenter(selectedInMorph()).dx);
        }
        final collapsedDx = collapseSamples.last;

        chrome.show();
        await tester.pump();
        final expandSamples = <double>[];
        for (var elapsed = 0; elapsed < 760; elapsed += 40) {
          await tester.pump(const Duration(milliseconds: 40));
          if (morph.evaluate().isNotEmpty) {
            expandSamples.add(tester.getCenter(selectedInMorph()).dx);
          }
        }

        final minAllowed = (config.onRight ? restCenter.dx : collapsedDx) - 1.0;
        final maxAllowed = (config.onRight ? collapsedDx : restCenter.dx) + 1.0;
        for (final dx in [...collapseSamples, ...expandSamples]) {
          expect(
            dx,
            inInclusiveRange(minAllowed, maxAllowed),
            reason:
                '${config.label}: dx=$dx exceeded [$minAllowed, $maxAllowed] '
                '(rest=${restCenter.dx}, collapsed=$collapsedDx)',
          );
        }
      },
    );
  }

  testWidgets(
    'GlassNavigationDock draws a neutral achromatic resting capsule and '
    'supports drag selection',
    (tester) async {
      var selected = 0;
      const destinations = [
        NavigationDockDestination(
          glyph: AppGlyphs.dashboard,
          label: 'Dashboard',
        ),
        NavigationDockDestination(glyph: AppGlyphs.proxies, label: 'Proxies'),
        NavigationDockDestination(glyph: AppGlyphs.profiles, label: 'Profiles'),
        NavigationDockDestination(glyph: AppGlyphs.tools, label: 'Tools'),
      ];

      await tester.pumpWidget(
        TestApp(
          liquidGlass: LiquidGlassQuality.ultra,
          child: StatefulBuilder(
            builder: (_, setState) => Align(
              alignment: Alignment.bottomCenter,
              child: GlassNavigationDock(
                destinations: destinations,
                selectedIndex: selected,
                onSelected: (index) => setState(() => selected = index),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final dock = find.byType(GlassNavigationDock);
      final filledPillsAtRest = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: dock, matching: find.byType(DecoratedBox)),
          )
          .where((box) {
            final decoration = box.decoration;
            return decoration is ShapeDecoration &&
                decoration.color != null &&
                decoration.color!.a > 0;
          })
          .toList();
      expect(filledPillsAtRest, hasLength(1));
      final color =
          (filledPillsAtRest.single.decoration as ShapeDecoration).color!;
      expect(color.r, closeTo(color.g, 1e-6));
      expect(color.g, closeTo(color.b, 1e-6));

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Dashboard')),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await gesture.moveTo(tester.getCenter(find.text('Tools')));
      await tester.pump(const Duration(milliseconds: 80));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(selected, 3);
    },
  );
}
