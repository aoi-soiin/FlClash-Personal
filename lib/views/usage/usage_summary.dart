import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/usage_period.dart';
import 'package:fl_clash/providers/usage.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/percent_ring.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/rolling_figure.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'usage_bars.dart';

part 'usage_ring.dart';

String usageRangeTitle(BuildContext context, UsageRange range) =>
    _usageRangeName(context, range) ?? usageRangeDates(context, range);

String? _usageRangeName(BuildContext context, UsageRange range) {
  final l = context.appLocalizations;
  return switch ((range.period, range.offset)) {
    (UsagePeriod.day, 0) => l.usageToday,
    (UsagePeriod.day, 1) => l.usageYesterday,
    (UsagePeriod.week, 0) => l.usageThisWeek,
    (UsagePeriod.week, 1) => l.usageLastWeek,
    (UsagePeriod.month, 0) => l.usageThisMonth,
    (UsagePeriod.month, 1) => l.usageLastMonth,
    _ => null,
  };
}

String _usageRangeAge(BuildContext context, UsageRange range) {
  final l = context.appLocalizations;
  return switch (range.period) {
    UsagePeriod.day => l.daysAgo(range.offset),
    UsagePeriod.week => l.weeksAgo(range.offset),
    UsagePeriod.month => l.monthsAgo(range.offset),
  };
}

String usageRangeDates(BuildContext context, UsageRange range) {
  final locale = Localizations.localeOf(context).toString();
  final day = DateFormat.MMMd(locale);
  return switch (range.period) {
    UsagePeriod.day =>
      '${day.format(range.first)} '
          '${DateFormat.E(locale).format(range.first)}',
    UsagePeriod.week =>
      '${day.format(range.first)} – ${day.format(range.last)}',
    UsagePeriod.month => DateFormat.yMMM(locale).format(range.first),
  };
}

String usageBarName(BuildContext context, UsageRange range, int index) {
  final locale = Localizations.localeOf(context).toString();
  final date = range.dateOfBar(index);
  final day = DateFormat.MMMd(locale).format(date);
  return range.period == UsagePeriod.day
      ? '$day $index:00 – ${index + 1}:00'
      : '$day ${DateFormat.E(locale).format(date)}';
}

TextStyle _secondary(BuildContext context) => AppTextStyle.footnote
    .of(context)
    .toTabular
    .copyWith(color: context.colorScheme.onSurfaceVariant);

/// A card of figures, cornered as the grouped lists under it.
class UsageCard extends StatelessWidget {
  const UsageCard({super.key, required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: AppShape.all(AppCorner.listGroup),
      padding: padding,
      child: child,
    );
  }
}

String? usageFocusLabel(BuildContext context, UsageTrafficFocus focus) {
  final l = context.appLocalizations;
  return switch (focus) {
    UsageTrafficFocus.all => null,
    UsageTrafficFocus.proxy => l.usageProxyOnly,
    UsageTrafficFocus.direct => l.usageDirectOnly,
  };
}

class UsageFigures extends StatelessWidget {
  const UsageFigures({
    super.key,
    required this.sum,
    this.focus = UsageTrafficFocus.all,
    this.caption,
    this.style = AppTextStyle.largeTitle,
    this.unitStyle,
    this.ringSize = 76,
  });

  final UsageSum sum;
  final UsageTrafficFocus focus;
  final String? caption;
  final AppTextStyle style;
  final TextStyle? unitStyle;
  final double ringSize;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final secondary = _secondary(context);
    final caption = this.caption;
    final shown = sum.focused(focus);
    final resolvedUnitStyle =
        unitStyle ??
        AppTextStyle.subheadline
            .of(context)
            .copyWith(color: context.colorScheme.onSurfaceVariant);
    return Row(
      spacing: 16,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (caption != null)
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary,
                ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: RollingFigure(
                  value: shown.total,
                  label: dashboardTraffic(shown.total),
                  style: DashboardText.figure(context, style),
                  unitStyle: resolvedUnitStyle,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    for (final (glyph, label, value) in [
                      (AppGlyphs.arrowDown, l.download, shown.down),
                      (AppGlyphs.arrowUp, l.upload, shown.up),
                    ])
                      Semantics(
                        label: label,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 3,
                          children: [
                            GlyphIcon(
                              glyph,
                              size: footnoteGlyphSize,
                              color: secondary.color,
                            ),
                            RollingFigure(
                              value: value,
                              label: dashboardTraffic(value),
                              style: secondary,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _UsageRing(sum: sum, focus: focus, size: ringSize),
      ],
    );
  }
}

class UsageSplit extends StatelessWidget {
  const UsageSplit({
    super.key,
    required this.sum,
    this.focus = UsageTrafficFocus.all,
    this.onFocusChanged,
  });

  final UsageSum sum;
  final UsageTrafficFocus focus;
  final ValueChanged<UsageTrafficFocus>? onFocusChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final baseFill = context.raisedSurfaceLevel.colorOf(colorScheme);
    final selectedFill = Color.alphaBlend(
      colorScheme.primary.withValues(alpha: dark ? 0.16 : 0.09),
      baseFill,
    );
    final selectedSide = BorderSide(
      color: colorScheme.primary.withValues(alpha: dark ? 0.85 : 0.75),
      width: 1.5,
    );
    final onChanged = onFocusChanged;
    return Row(
      spacing: 10,
      children: [
        for (final (target, label, value, color) in [
          (
            UsageTrafficFocus.proxy,
            l.usageProxy,
            sum.proxy,
            colorScheme.primary,
          ),
          (
            UsageTrafficFocus.direct,
            l.direct,
            sum.direct,
            DashboardColors.of(context).series2,
          ),
        ])
          Expanded(
            child: FigureCard(
              dot: color,
              label: label,
              figure: dashboardTraffic(value),
              animatedValue: value,
              isSelected: focus == target,
              dimmed: focus != UsageTrafficFocus.all && focus != target,
              fill: focus == target ? selectedFill : null,
              side: focus == target ? selectedSide : BorderSide.none,
              onPressed: onChanged == null
                  ? null
                  : () => onChanged(
                      focus == target ? UsageTrafficFocus.all : target,
                    ),
            ),
          ),
      ],
    );
  }
}

class UsageBar extends StatelessWidget {
  const UsageBar({
    super.key,
    required this.sum,
    required this.peak,
    required this.height,
    required this.maxWidth,
    required this.proxy,
    required this.direct,
    this.emptyHeight = 0,
  });

  final UsageSum sum;
  final int peak;
  final double height;
  final double maxWidth;
  final Color proxy;
  final Color direct;

  /// How much of an hour or day with no traffic is still drawn.
  final double emptyHeight;

  @override
  Widget build(BuildContext context) {
    final track = DashboardColors.of(context).track;
    final total = sum.total == 0
        ? emptyHeight
        : math.max(3.0, height * sum.total / peak);
    final lower = sum.proxy == 0
        ? 0.0
        : math.min(total, math.max(2.0, total * sum.proxy / sum.total));
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ClipRSuperellipse(
          clipper: const _BarClipper(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: sum.total == 0 ? track : direct,
                child: SizedBox(height: total - lower),
              ),
              ColoredBox(
                color: proxy,
                child: SizedBox(height: lower),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A bar's corner by its width, so a thin one and a wide one keep one shape.
double usageBarRadius(double width) =>
    math.min(AppCorner.sm, (width / 4).roundToDouble());

RSuperellipse usageBarShape(Rect rect) =>
    AppRadius.all(usageBarRadius(rect.width)).toRSuperellipse(rect);

class _BarClipper extends CustomClipper<RSuperellipse> {
  const _BarClipper();

  @override
  RSuperellipse getClip(Size size) => usageBarShape(Offset.zero & size);

  @override
  bool shouldReclip(_BarClipper oldClipper) => false;
}

class UsageSummary extends StatelessWidget {
  const UsageSummary({
    super.key,
    required this.range,
    required this.bars,
    required this.selected,
    required this.onSelect,
    required this.onOlder,
    required this.onNewer,
    required this.wide,
    this.focus = UsageTrafficFocus.all,
    this.onFocusChanged,
  });

  static const _sideWidth = 280.0;
  static const _blockSpacing = 14.0;

  final UsageRange range;
  final List<UsageSum> bars;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final VoidCallback onOlder;
  final VoidCallback? onNewer;
  final bool wide;
  final UsageTrafficFocus focus;
  final ValueChanged<UsageTrafficFocus>? onFocusChanged;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    final sum = selected != null && selected < bars.length
        ? bars[selected]
        : usageSumOf(bars);
    final shownBars = focus == UsageTrafficFocus.all
        ? bars
        : [for (final bar in bars) bar.focused(focus)];
    final onFocus = onFocusChanged;
    final header = _Header(
      range: range,
      selected: selected,
      focus: focus,
      onClearFocus: onFocus == null
          ? null
          : () => onFocus(UsageTrafficFocus.all),
      onOlder: onOlder,
      onNewer: onNewer,
    );
    final chart = _Chart(
      range: range,
      bars: shownBars,
      selected: selected,
      onSelect: onSelect,
      wide: wide,
    );
    final figures = UsageFigures(sum: sum, focus: focus);
    final split = UsageSplit(sum: sum, focus: focus, onFocusChanged: onFocus);
    return UsageCard(
      padding: wide ? LargeCardInsets.wide : LargeCardInsets.narrow,
      child: wide
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 32,
                children: [
                  SizedBox(
                    width: _sideWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: _blockSpacing),
                        figures,
                        const Expanded(child: SizedBox(height: _blockSpacing)),
                        split,
                      ],
                    ),
                  ),
                  Expanded(child: chart),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _blockSpacing,
              children: [header, figures, chart, split],
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.range,
    required this.selected,
    required this.focus,
    required this.onClearFocus,
    required this.onOlder,
    required this.onNewer,
  });

  final UsageRange range;
  final int? selected;
  final UsageTrafficFocus focus;
  final VoidCallback? onClearFocus;
  final VoidCallback onOlder;
  final VoidCallback? onNewer;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final selected = this.selected;
    final title = usageRangeTitle(context, range);
    final subtitle = selected != null
        ? title
        : _usageRangeName(context, range) == null
        ? _usageRangeAge(context, range)
        : usageRangeDates(context, range);
    final focusLabel = usageFocusLabel(context, focus);
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: Text(
                      selected == null
                          ? title
                          : usageBarName(context, range, selected),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.headline.of(context),
                    ),
                  ),
                  if (focusLabel != null)
                    _FocusBadge(
                      focus: focus,
                      label: focusLabel,
                      onTap: onClearFocus,
                    ),
                ],
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _secondary(context),
              ),
            ],
          ),
        ),
        TonalButtonTheme(
          size: TonalButtonSize.section,
          child: TonalButtonGroup(
            size: TonalButtonSize.section,
            children: [
              AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.chevronBack,
                  tooltip: l.usagePrevious,
                  onPressed: onOlder,
                ),
              ),
              AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.chevronForward,
                  tooltip: l.usageNext,
                  onPressed: onNewer,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FocusBadge extends StatelessWidget {
  const _FocusBadge({
    required this.focus,
    required this.label,
    required this.onTap,
  });

  final UsageTrafficFocus focus;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final dot = focus == UsageTrafficFocus.direct
        ? DashboardColors.of(context).series2
        : colorScheme.primary;
    final badge = DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.primary.withValues(alpha: dark ? 0.16 : 0.10),
        shape: AppShape.full,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            DecoratedBox(
              decoration: ShapeDecoration(color: dot, shape: AppShape.circle),
              child: const SizedBox.square(dimension: 6),
            ),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppTextStyle.caption2
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.primary),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return badge;
    return Semantics(
      button: true,
      selected: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: badge,
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({
    required this.range,
    required this.bars,
    required this.selected,
    required this.onSelect,
    required this.wide,
  });

  final UsageRange range;
  final List<UsageSum> bars;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final bool wide;

  static const _peakClearance = 8.0;

  static const _wideBarsHeight = 202.0;

  @override
  Widget build(BuildContext context) {
    final peak = bars.fold(0, (value, bar) => math.max(value, bar.total));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 2 * _peakClearance,
                child: Row(
                  spacing: 8,
                  children: [
                    RollingFigure(
                      value: peak,
                      label: dashboardTraffic(peak),
                      style: AppTextStyle.caption2
                          .of(context)
                          .toTabular
                          .copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const Expanded(child: Divider(height: 1)),
                  ],
                ),
              ),
              UsageBars(
                range: range,
                bars: bars,
                selected: selected,
                onSelect: onSelect,
                height: wide ? _wideBarsHeight : 132,
                wide: wide,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          spacing: UsageBars.spacingOf(range, wide: wide),
          children: [
            for (var index = 0; index < bars.length; index++)
              Expanded(
                child: _AxisLabel(range: range, index: index, wide: wide),
              ),
          ],
        ),
      ],
    );
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel({
    required this.range,
    required this.index,
    required this.wide,
  });

  final UsageRange range;
  final int index;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = switch (range.period) {
      UsagePeriod.day => index % (wide ? 3 : 6) == 0 ? '$index' : '',
      UsagePeriod.week =>
        usageDay(range.dateOfBar(index)) == usageDay(DateTime.now())
            ? context.appLocalizations.usageToday
            : DateFormat.E(
                Localizations.localeOf(context).toString(),
              ).format(range.dateOfBar(index)),
      UsagePeriod.month => index % (wide ? 5 : 7) == 0 ? '${index + 1}' : '',
    };
    // Wider than its bar on purpose: only every few bars carry one.
    return SizedBox(
      height: 14,
      child: OverflowBox(
        minWidth: 0,
        maxWidth: 40,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: AppTextStyle.caption2
              .of(context)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
