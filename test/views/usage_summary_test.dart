import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/usage_period.dart';
import 'package:fl_clash/ui/percent_ring.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/usage/usage.dart';
import 'package:fl_clash/views/usage/usage_summary.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/test_app.dart';

Future<void> _show(
  WidgetTester tester,
  UsagePeriod period,
  int offset, {
  int? selected,
  bool wide = false,
}) async {
  tester.view.physicalSize = wide
      ? const Size(1000, 800)
      : const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final range = UsageRange(period, offset, DateTime(2024, 3, 14));
  await tester.pumpWidget(
    TestApp(
      wrapInProviderScope: true,
      child: SingleChildScrollView(
        child: UsageSummary(
          range: range,
          bars: List.filled(range.barCount, const UsageSum()),
          selected: selected,
          onSelect: (_) {},
          onOlder: () {},
          onNewer: () {},
          wide: wide,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectHeader(WidgetTester tester, String first, String second) {
  expect(find.text(first), findsOneWidget);
  expect(find.text(second), findsOneWidget);
  expect(
    tester.getTopLeft(find.text(first)).dy,
    lessThan(tester.getTopLeft(find.text(second)).dy),
  );
}

void main() {
  setUpAll(initializeDateFormatting);

  testWidgets('nonempty day, week and month bars paint both traffic segments', (
    tester,
  ) async {
    for (final period in UsagePeriod.values) {
      final range = UsageRange(period, 0, DateTime(2026, 12, 16));
      await tester.pumpWidget(
        TestApp(
          child: Center(
            child: SizedBox(
              width: 288,
              child: UsageBars(
                key: ValueKey(period),
                range: range,
                bars: [
                  const UsageSum(proxyDown: 30, directUp: 70),
                  for (var i = 1; i < range.barCount; i++) const UsageSum(),
                ],
                selected: null,
                height: 120,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final fills = find.descendant(
        of: find.byType(UsageBar).first,
        matching: find.byType(ColoredBox),
      );
      expect(tester.getSize(fills.first).width, greaterThan(0));
      expect(tester.getSize(fills.first).height, 120);
      expect(tester.getSize(fills.last).height, closeTo(36, 0.01));
      expect(
        tester.getSize(fills.last).width,
        tester.getSize(fills.first).width,
      );
    }
  });

  testWidgets('digits roll and the ring retargets during a period change', (
    tester,
  ) async {
    Future<void> show(UsageSum sum) => tester.pumpWidget(
      TestApp(
        child: Center(
          child: SizedBox(width: 260, child: UsageFigures(sum: sum)),
        ),
      ),
    );
    double fraction() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<PercentRingPainter>()
        .single
        .value;
    await show(const UsageSum(directDown: 1024));
    await tester.pumpAndSettle();
    await show(const UsageSum(proxyDown: 1048576));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fraction(), inExclusiveRange(0, 1));
    expect(find.text('1 MB'), findsNothing);
    expect(find.bySemanticsLabel('1 MB'), findsWidgets);
    await show(const UsageSum(proxyDown: 1024, directDown: 3072));
    await tester.pumpAndSettle();
    expect(fraction(), 0.25);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('4 KB'), findsWidgets);
  });

  testWidgets('the ring distinguishes no traffic from direct-only traffic', (
    tester,
  ) async {
    for (final (sum, value, label) in [
      (const UsageSum(), '—', 'No traffic yet'),
      (const UsageSum(directDown: 1), '0%', '0% proxied'),
      (const UsageSum(proxyUp: 1, directDown: 99), '1%', '1% proxied'),
      (const UsageSum(proxyDown: 1), '100%', '100% proxied'),
    ]) {
      await tester.pumpWidget(
        TestApp(
          child: Center(
            child: SizedBox(
              width: 260,
              child: UsageFigures(sum: sum, ringSize: 70),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(value), findsOneWidget);
      expect(
        find.text('Proxy'),
        sum.total == 0 ? findsNothing : findsOneWidget,
      );
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
  });

  for (final (period, offset, first, second) in [
    (UsagePeriod.day, 0, 'Today', 'Mar 14 Thu'),
    (UsagePeriod.day, 1, 'Yesterday', 'Mar 13 Wed'),
    (UsagePeriod.day, 2, 'Mar 12 Tue', '2 days ago'),
    (UsagePeriod.week, 0, 'This week', 'Mar 11 – Mar 17'),
    (UsagePeriod.week, 1, 'Last week', 'Mar 4 – Mar 10'),
    (UsagePeriod.week, 2, 'Feb 26 – Mar 3', '2 weeks ago'),
    (UsagePeriod.month, 0, 'This month', 'Mar 2024'),
    (UsagePeriod.month, 1, 'Last month', 'Feb 2024'),
    (UsagePeriod.month, 2, 'Jan 2024', '2 months ago'),
  ]) {
    testWidgets('${period.name} $offset back is headed $first, $second', (
      tester,
    ) async {
      await _show(tester, period, offset);

      _expectHeader(tester, first, second);
    });
  }

  for (final (name, insets, left, top) in [
    ('narrow', LargeCardInsets.narrow, 20.0, 18.0),
    ('wide', LargeCardInsets.wide, 22.0, 20.0),
  ]) {
    testWidgets('the $name card insets are $left and $top', (tester) async {
      await tester.pumpWidget(
        TestApp(
          child: Align(
            alignment: Alignment.topLeft,
            child: UsageCard(
              padding: insets,
              child: const SizedBox(key: Key('content'), width: 50, height: 50),
            ),
          ),
        ),
      );

      final card = tester.getRect(find.byType(UsageCard));
      final content = tester.getRect(find.byKey(const Key('content')));
      expect(content.left - card.left, left);
      expect(content.top - card.top, top);
      expect(card.right - content.right, left);
      expect(card.bottom - content.bottom, top);
    });
  }

  testWidgets('the wide card keeps its title against its figures as a phone '
      'does and leaves the spare height under them', (tester) async {
    await _show(tester, UsagePeriod.day, 0);
    final phoneGap =
        tester.getTopLeft(find.byType(UsageFigures)).dy -
        tester.getTopLeft(find.text('Today')).dy;
    await _show(tester, UsagePeriod.day, 0, wide: true);

    final figures = tester.getRect(find.byType(UsageFigures));
    final split = tester.getRect(find.byType(UsageSplit));
    final bars = tester.getRect(find.byType(UsageBars));
    expect(figures.top - tester.getTopLeft(find.text('Today')).dy, phoneGap);
    expect(split.top - figures.bottom, greaterThan(14));
    final card = tester.getRect(find.byType(UsageCard));
    expect(split.bottom, card.bottom - LargeCardInsets.wide.bottom);
    expect(bars.bottom + 6 + 14, split.bottom);
    expect(card.height, 278);
  });

  testWidgets('a picked bar is named above its period', (tester) async {
    await _show(tester, UsagePeriod.week, 2, selected: 0);

    _expectHeader(tester, 'Feb 26 Mon', 'Feb 26 – Mar 3');
    expect(find.text('2 weeks ago'), findsNothing);
  });

  testWidgets('domain rank row splits proxy and direct bar segments', (
    tester,
  ) async {
    await tester.pumpWidget(
      const TestApp(
        wrapInProviderScope: true,
        child: Center(
          child: SizedBox(
            width: 320,
            child: UsageRankRow(
              dimension: UsageDimension.domain,
              rank: (name: 'example.com', up: 25, down: 75, direct: 40),
              largest: 100,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bars = tester
        .widgetList<AnimatedFractionallySizedBox>(
          find.byType(AnimatedFractionallySizedBox),
        )
        .toList();
    expect(bars, hasLength(2));
    expect(bars.first.widthFactor, closeTo(1.0, 0.01));
    expect(bars.last.widthFactor, closeTo(0.6, 0.01));
  });
}
