import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

enum _Mode { rule, global, direct }

const _options = [
  GlassSegmentedOption(
    value: _Mode.rule,
    label: 'Rule',
    glyph: AppGlyphs.rules,
  ),
  GlassSegmentedOption(
    value: _Mode.global,
    label: 'Global',
    glyph: AppGlyphs.proxies,
  ),
  GlassSegmentedOption(
    value: _Mode.direct,
    label: 'Direct',
    glyph: AppGlyphs.target,
  ),
];

void main() {
  Future<void> pumpSlider(
    WidgetTester tester, {
    required _Mode value,
    required ValueChanged<_Mode> onChanged,
    LiquidGlassQuality? liquidGlass,
    bool disableAnimations = false,
    TextDirection textDirection = TextDirection.ltr,
    double width = 320,
  }) async {
    await tester.pumpWidget(
      TestApp(
        liquidGlass: liquidGlass,
        child: Directionality(
          textDirection: textDirection,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: width,
                  child: GlassSegmentedSlider<_Mode>(
                    options: _options,
                    value: value,
                    onChanged: onChanged,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'mounts backdrop and content LiquidGlass lenses on ultra only while lifted without chromatic dispersion',
    (tester) async {
      var selected = _Mode.rule;
      await pumpSlider(
        tester,
        value: selected,
        liquidGlass: LiquidGlassQuality.ultra,
        onChanged: (next) => selected = next,
      );

      expect(find.byType(LiquidGlass), findsNothing);

      await tester.tap(find.text('Direct'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(selected, _Mode.direct);
      final panes = tester
          .widgetList<LiquidGlass>(find.byType(LiquidGlass))
          .toList();
      expect(panes, hasLength(2));
      expect(panes.every((pane) => pane.style.dispersion == 0), isTrue);
      expect(panes.every((pane) => pane.style.refraction > 0), isTrue);

      await pumpSlider(
        tester,
        value: selected,
        liquidGlass: LiquidGlassQuality.ultra,
        onChanged: (next) => selected = next,
      );
      await tester.pumpAndSettle();

      expect(find.byType(LiquidGlass), findsNothing);
    },
  );

  testWidgets(
    'mounts only the backdrop LiquidGlass lens on standard quality while dragging',
    (tester) async {
      var selected = _Mode.rule;
      await pumpSlider(
        tester,
        value: selected,
        liquidGlass: LiquidGlassQuality.standard,
        onChanged: (next) => selected = next,
      );

      final start = tester.getCenter(find.text('Rule'));
      final end = tester.getCenter(find.text('Global'));
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(end);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byType(LiquidGlass), findsOneWidget);

      await gesture.up();
      await tester.pump();
      expect(selected, _Mode.global);

      await pumpSlider(
        tester,
        value: selected,
        liquidGlass: LiquidGlassQuality.standard,
        onChanged: (next) => selected = next,
      );
      await tester.pumpAndSettle();

      expect(find.byType(LiquidGlass), findsNothing);
    },
  );

  testWidgets(
    'never mounts LiquidGlass when glass is disabled while still dragging and tapping',
    (tester) async {
      var selected = _Mode.rule;
      await pumpSlider(
        tester,
        value: selected,
        onChanged: (next) => selected = next,
      );

      expect(find.byType(LiquidGlass), findsNothing);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Rule')),
      );
      await gesture.moveTo(tester.getCenter(find.text('Direct')));
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byType(LiquidGlass), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(selected, _Mode.direct);
      expect(find.byType(LiquidGlass), findsNothing);
    },
  );

  testWidgets(
    'cancelling a drag restores selection without invoking onChanged',
    (tester) async {
      var selected = _Mode.rule;
      var calls = 0;
      await pumpSlider(
        tester,
        value: selected,
        liquidGlass: LiquidGlassQuality.ultra,
        onChanged: (next) {
          calls++;
          selected = next;
        },
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Rule')),
      );
      await gesture.moveTo(tester.getCenter(find.text('Direct')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(selected, _Mode.rule);
      expect(find.byType(LiquidGlass), findsNothing);
    },
  );

  testWidgets('vertical scroll inside a scroll view does not switch segment', (
    tester,
  ) async {
    var selected = _Mode.rule;
    var calls = 0;
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      TestApp(
        liquidGlass: LiquidGlassQuality.ultra,
        child: SingleChildScrollView(
          controller: controller,
          child: SizedBox(
            height: 1600,
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: 320,
                  child: GlassSegmentedSlider<_Mode>(
                    options: _options,
                    value: selected,
                    onChanged: (next) {
                      calls++;
                      selected = next;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.drag(find.text('Direct'), const Offset(0, -180));
    await tester.pumpAndSettle();

    expect(calls, 0);
    expect(selected, _Mode.rule);
    expect(controller.offset, greaterThan(0));
    expect(find.byType(LiquidGlass), findsNothing);
  });

  testWidgets('reduced motion switches immediately without mounting glass', (
    tester,
  ) async {
    var selected = _Mode.rule;
    await pumpSlider(
      tester,
      value: selected,
      liquidGlass: LiquidGlassQuality.ultra,
      disableAnimations: true,
      onChanged: (next) => selected = next,
    );

    await tester.tap(find.text('Global'));
    await tester.pump();

    expect(selected, _Mode.global);
    expect(find.byType(LiquidGlass), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('RTL drag resolves segments in visual order', (tester) async {
    var selected = _Mode.rule;
    await pumpSlider(
      tester,
      value: selected,
      textDirection: TextDirection.rtl,
      onChanged: (next) => selected = next,
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Rule')),
    );
    await gesture.moveTo(tester.getCenter(find.text('Direct')));
    await tester.pump(const Duration(milliseconds: 60));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(selected, _Mode.direct);
  });

  testWidgets(
    'text-only options render at compact height with transient lens',
    (tester) async {
      var selected = _Mode.rule;
      const textOptions = [
        GlassSegmentedOption(value: _Mode.rule, label: 'Connections'),
        GlassSegmentedOption(value: _Mode.direct, label: 'DNS'),
      ];
      await tester.pumpWidget(
        TestApp(
          liquidGlass: LiquidGlassQuality.ultra,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 320,
                child: GlassSegmentedSlider<_Mode>(
                  height: viewSwitcherHeight,
                  options: textOptions,
                  value: selected,
                  onChanged: (next) => selected = next,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(GlyphIcon), findsNothing);
      expect(find.byType(LiquidGlass), findsNothing);

      final press = await tester.startGesture(
        tester.getCenter(find.text('Connections')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 300));
      final lens = tester.getRect(find.byType(LiquidGlass).first);
      final track = tester.getRect(find.byType(GlassSegmentedSlider<_Mode>));
      expect(lens.height, closeTo(track.height + 10, 0.1));
      expect(lens.center.dy, closeTo(track.center.dy, 0.1));
      await press.up();
      await tester.pumpAndSettle();

      await tester.tap(find.text('DNS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(selected, _Mode.direct);
      expect(find.byType(LiquidGlass), findsNWidgets(2));

      await tester.pumpAndSettle();
      expect(find.byType(LiquidGlass), findsNothing);
    },
  );

  testWidgets('does not emit haptic feedback on tap or drag', (tester) async {
    final haptics = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    var selected = _Mode.rule;
    await pumpSlider(
      tester,
      value: selected,
      onChanged: (next) => selected = next,
    );

    await tester.tap(find.text('Global'));
    await tester.pumpAndSettle();
    expect(selected, _Mode.global);

    final start = tester.getCenter(find.text('Global'));
    final end = tester.getCenter(find.text('Direct'));
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();

    expect(haptics, isEmpty);
  });
}
