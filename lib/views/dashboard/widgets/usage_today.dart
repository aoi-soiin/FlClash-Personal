import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/usage_period.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/usage.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/percent_ring.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/usage/usage.dart';
import 'package:fl_clash/views/usage/usage_bars.dart';
import 'package:fl_clash/views/usage/usage_summary.dart';
import 'package:fl_clash/widgets/rolling_figure.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'card.dart';

class UsageTodayCard extends ConsumerWidget {
  const UsageTodayCard({super.key});

  static const _bodyHeight = 66.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final recording = ref.watch(
      appSettingProvider.select((state) => state.trafficStatistics),
    );
    final density = DashboardDensityScope.of(context);
    void open() => showUsageSheet(context);
    if (density.isDesktop) {
      return DashboardCard(
        semanticLabel: l.trafficUsage,
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: density.isCompact ? 6 : 8,
          children: [
            DashboardCardHeader(
              glyph: AppGlyphs.dataUsage,
              title: l.trafficUsage,
              scalesDown: true,
              trailing: [
                DashboardIconButton(
                  glyph: AppGlyphs.chevronForward,
                  tooltip: l.details(l.trafficUsage),
                  onPressed: open,
                ),
              ],
            ),
            Expanded(child: recording ? const _Recent() : const _CellOff()),
          ],
        ),
      );
    }
    if (system.isAndroid ||
        const bool.fromEnvironment('ANDROID_DASHBOARD_PREVIEW')) {
      return _AndroidUsageCard(recording: recording);
    }
    return DashboardCard(
      semanticLabel: l.trafficUsage,
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.dataUsage,
            title: l.trafficUsage,
            chevron: true,
          ),
          SizedBox(
            height: _bodyHeight * DashboardDensityScope.scaleOf(context),
            child: recording ? const _Recent() : const _Off(),
          ),
        ],
      ),
    );
  }
}

class _AndroidUsageCard extends ConsumerStatefulWidget {
  const _AndroidUsageCard({required this.recording});

  final bool recording;

  @override
  ConsumerState<_AndroidUsageCard> createState() => _AndroidUsageCardState();
}

class _AndroidUsageCardState extends ConsumerState<_AndroidUsageCard> {
  var _period = UsagePeriod.day;
  UsageSum? _last;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final recording = widget.recording;
    final period = _period;
    final density = DashboardDensityScope.of(context);
    final padding = dashboardCardPadding(density);
    final radius = dashboardCardRadius(density);
    return DashboardCard(
      padding: EdgeInsets.zero,
      semanticLabel: l.trafficUsage,
      onTap: () => showUsageSheet(context),
      child: TickBuilder(
        duration: const Duration(minutes: 1),
        builder: (context, _) {
          final now = DateTime.now();
          UsageSum? sum;
          var hasError = false;
          if (recording) {
            final totals = {
              for (final item in UsagePeriod.values)
                item: () {
                  final range = UsageRange(item, 0, now);
                  return ref.watch(usageTotalProvider(range.from, range.to));
                }(),
            };
            final result = totals[period]!;
            hasError = result.hasError;
            sum = result.value ?? _last;
            if (sum != null) _last = sum;
          }
          return Stack(
            children: [
              if (recording && sum != null)
                Positioned.fill(
                  child: ClipRSuperellipse(
                    borderRadius: AppRadius.all(radius),
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: _UsageArcBackdrop(sum: sum),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: padding,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final pickerWidth = math.min(
                      162.0,
                      constraints.maxWidth * 0.50,
                    );
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        SizedBox(
                          height: 36,
                          child: Row(
                            spacing: 8,
                            children: [
                              Expanded(
                                child: DashboardCardHeader(
                                  glyph: AppGlyphs.dataUsage,
                                  title: l.trafficUsage,
                                  scalesDown: true,
                                  chevron: !recording,
                                ),
                              ),
                              if (recording)
                                SizedBox(
                                  width: pickerWidth,
                                  child: UsagePeriodPicker(
                                    compact: true,
                                    value: period,
                                    onChanged: (value) =>
                                        setState(() => _period = value),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 114 * DashboardDensityScope.scaleOf(context),
                          child: !recording
                              ? const _Off()
                              : hasError
                              ? Center(child: Text(l.error))
                              : sum == null
                              ? const SizedBox.shrink()
                              : RepaintBoundary(
                                  child: _ArcPeriodFigures(
                                    period: period,
                                    sum: sum,
                                    pickerWidth: pickerWidth,
                                  ),
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UsageArcBackdrop extends StatefulWidget {
  const _UsageArcBackdrop({required this.sum});

  final UsageSum sum;

  @override
  State<_UsageArcBackdrop> createState() => _UsageArcBackdropState();
}

class _UsageArcBackdropState extends State<_UsageArcBackdrop>
    with SingleTickerProviderStateMixin {
  static final _blendSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 576,
    ratio: 1,
  );

  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  late final UsageSpring _value = UsageSpring(0, clamp01: true);
  late final UsageSpring _emptyBlend = UsageSpring(_targetEmpty, clamp01: true);
  double _origin = 0;
  var _started = false;

  bool get _isEmpty => widget.sum.total == 0;
  double get _targetValue => _isEmpty ? 0 : widget.sum.proxyPercent / 100;
  double get _targetEmpty => _isEmpty ? 1 : 0;

  void _tick(Duration elapsed) {
    final t = _origin + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final done =
        _value.isDone(t, tolerance: 0.001) &&
        _emptyBlend.isDone(t, tolerance: 0.005);
    if (done) {
      _ticker.stop();
      _value.snap(_value.target, t);
      _emptyBlend.snap(_emptyBlend.target, t);
    }
    _time.value = t;
  }

  void _snap() {
    _ticker.stop();
    final t = _time.value;
    _value.snap(_targetValue, t);
    _emptyBlend.snap(_targetEmpty, t);
  }

  void _retarget() {
    final target = _targetValue;
    final targetEmpty = _targetEmpty;
    if ((_value.target - target).abs() <= 1e-6 &&
        (_emptyBlend.target - targetEmpty).abs() <= 1e-6) {
      return;
    }
    final t = _time.value;
    _value.retarget(target, t, usageSpring);
    _emptyBlend.retarget(targetEmpty, t, _blendSpring);
    if (!_ticker.isActive) {
      _origin = t;
      _ticker.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (context.disableAnimations) {
        _snap();
      } else {
        _retarget();
      }
    } else if (context.disableAnimations && _ticker.isActive) {
      _snap();
    }
  }

  @override
  void didUpdateWidget(_UsageArcBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sum == widget.sum) return;
    if (context.disableAnimations) {
      _snap();
    } else {
      _retarget();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final dark = colorScheme.brightness == Brightness.dark;
    final emptyTarget = _isEmpty;
    final textDirection = Directionality.of(context);
    return ValueListenableBuilder<double>(
      valueListenable: _time,
      builder: (context, t, _) {
        final value = _value.valueAt(t).clamp(0.0, 1.0);
        final emptyMix = _emptyBlend.valueAt(t).clamp(0.0, 1.0);
        final off = Color.lerp(colors.series2, colors.track, emptyMix)!;
        final showEmpty = emptyTarget && value < 0.005;
        return CustomPaint(
          painter: PercentArcPainter(
            value: value,
            empty: showEmpty,
            on: colorScheme.primary,
            off: off,
            wash: colorScheme.primary.withValues(alpha: dark ? 0.11 : 0.065),
            textDirection: textDirection,
          ),
        );
      },
    );
  }
}

class _ArcPeriodFigures extends StatelessWidget {
  const _ArcPeriodFigures({
    required this.period,
    required this.sum,
    required this.pickerWidth,
  });

  final UsagePeriod period;
  final UsageSum sum;
  final double pickerWidth;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final caption = switch (period) {
      UsagePeriod.day => l.usageTodayProxy,
      UsagePeriod.week => l.usageThisWeekProxy,
      UsagePeriod.month => l.usageThisMonthProxy,
    };
    final labelStyle = DashboardText.label(context);
    final figureStyle = AppTextStyle.subheadline
        .of(context, emphasized: true)
        .toTabular;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colorScheme.primary,
                          shape: AppShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 6),
                      ),
                      Flexible(
                        child: Text(
                          caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle,
                        ),
                      ),
                    ],
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: RollingFigure(
                      value: sum.proxy,
                      label: dashboardTraffic(sum.proxy),
                      style: DashboardText.figure(
                        context,
                        AppTextStyle.largeTitle,
                      ),
                      unitStyle: DashboardText.unit(
                        context,
                        AppTextStyle.footnote,
                      ),
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 24,
                  children: [
                    _ArcSplitItem(
                      label: l.total,
                      value: sum.total,
                      labelStyle: labelStyle,
                      figureStyle: figureStyle,
                    ),
                    _ArcSplitItem(
                      label: l.direct,
                      value: sum.direct,
                      color: colors.series2,
                      labelStyle: labelStyle,
                      figureStyle: figureStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _buildShare(context),
      ],
    );
  }

  Widget _buildShare(BuildContext context) {
    final l = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final scale = DashboardDensityScope.scaleOf(context);
    final empty = sum.total == 0;
    final percent = sum.proxyPercent;
    return SizedBox(
      width: math.min(96.0, pickerWidth * 0.58),
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: 10 * scale),
          child: Semantics(
            label: empty ? l.usageNoTraffic : l.usageProxyShare(percent),
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RollingFigure(
                    value: percent,
                    label: empty ? '—' : '$percent%',
                    style: AppTextStyle.pageTitle
                        .of(context, emphasized: true)
                        .toTabular
                        .copyWith(
                          color: empty
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.primary,
                        ),
                  ),
                ),
                if (!empty)
                  Text(
                    l.usageProxy,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcSplitItem extends StatelessWidget {
  const _ArcSplitItem({
    required this.label,
    required this.value,
    this.color,
    required this.labelStyle,
    required this.figureStyle,
  });

  final String label;
  final int value;
  final Color? color;
  final TextStyle labelStyle;
  final TextStyle figureStyle;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        if (color == null)
          Text(label, style: labelStyle)
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: color,
                  shape: AppShape.circle,
                ),
                child: const SizedBox.square(dimension: 6),
              ),
              Text(label, style: labelStyle),
            ],
          ),
        RollingFigure(
          value: value,
          label: dashboardTraffic(value),
          style: figureStyle,
        ),
      ],
    );
  }
}

class _Off extends ConsumerWidget {
  const _Off();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    return Row(
      spacing: 16,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.disabled,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.title2
                    .of(context, emphasized: true)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
              Text(
                l.usageNotRecording,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.label(context),
              ),
            ],
          ),
        ),
        // The button fills one level above the surface it stands on.
        SurfaceScope(
          level: SurfaceLevel.card,
          child: TonalButton(
            label: l.turnOn,
            onPressed: () => turnOnUsage(ref),
          ),
        ),
      ],
    );
  }
}

/// The grid's cell is too narrow for the notice beside its button.
class _CellOff extends ConsumerWidget {
  const _CellOff();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.disabled,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.title2
              .of(context, emphasized: true)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        Text(
          l.usageNotRecording,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashboardText.label(context),
        ),
        const Spacer(),
        SurfaceScope(
          level: SurfaceLevel.card,
          child: TonalButton(
            label: l.turnOn,
            onPressed: () => turnOnUsage(ref),
          ),
        ),
      ],
    );
  }
}

class _Recent extends ConsumerStatefulWidget {
  const _Recent();

  @override
  ConsumerState<_Recent> createState() => _RecentState();
}

class _RecentState extends ConsumerState<_Recent> {
  @override
  void initState() {
    super.initState();
    // No design library is imported to load these.
    unawaited(initializeDateFormatting());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final state = ref.watch(usageRecentProvider);
    if (state.hasError) {
      return Text(l.error, style: DashboardText.label(context));
    }
    final recent = state.value;
    if (recent == null) {
      return const SizedBox.shrink();
    }
    final today = recent.days.last;
    final density = DashboardDensityScope.of(context);
    if (density.isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: density.isCompact ? 12 : 16,
        children: [
          _Total(sum: today),
          Expanded(child: _CellBars(days: recent.days)),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Expanded(child: _MobileTotal(sum: today)),
        _Bars(recent: recent),
      ],
    );
  }
}

class _MobileTotal extends StatelessWidget {
  const _MobileTotal({required this.sum});

  final UsageSum sum;

  @override
  Widget build(BuildContext context) {
    final total = sum.total.traffic;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text.rich(
            TextSpan(
              text: total.value,
              style: DashboardText.figure(context, AppTextStyle.display),
              children: [
                TextSpan(
                  text: ' ${total.unit}',
                  style: DashboardText.unit(context),
                ),
              ],
            ),
            maxLines: 1,
          ),
        ),
        const _TodayTag(),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.sum});

  final UsageSum sum;

  @override
  Widget build(BuildContext context) {
    final total = sum.total.traffic;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 6,
        children: [
          Text.rich(
            TextSpan(
              text: total.value,
              style: DashboardText.figure(context, AppTextStyle.title2),
              children: [
                TextSpan(
                  text: ' ${total.unit}',
                  style: DashboardText.unit(context, AppTextStyle.footnote),
                ),
              ],
            ),
            maxLines: 1,
          ),
          const _TodayTag(),
        ],
      ),
    );
  }
}

class _TodayTag extends StatelessWidget {
  const _TodayTag();

  static const verticalPadding = 2.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: verticalPadding,
      ),
      decoration: ShapeDecoration(color: colors.tone, shape: AppShape.full),
      child: Text(
        context.appLocalizations.usageToday,
        maxLines: 1,
        softWrap: false,
        style: AppTextStyle.caption2
            .of(context, emphasized: true)
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// The week along the foot of a grid cell, each day as wide as the cell
/// leaves it and without a label the cell has no row for.
class _CellBars extends StatelessWidget {
  const _CellBars({required this.days});

  static const _spacing = 6.0;
  static const _maxBarWidth = 28.0;

  final List<UsageSum> days;

  @override
  Widget build(BuildContext context) {
    final peak = days.fold(0, (value, day) => math.max(value, day.total));
    final proxy = context.colorScheme.primary;
    final direct = DashboardColors.of(context).series2;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: _spacing,
        children: [
          for (final day in days)
            Expanded(
              child: UsageBar(
                sum: day,
                peak: peak,
                height: constraints.maxHeight,
                maxWidth: _maxBarWidth,
                proxy: proxy,
                direct: direct,
                emptyHeight: 3,
              ),
            ),
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.recent});

  static const _width = 12.0;
  static const _spacing = 6.0;
  static const _labelGap = 5.0;

  final UsageRecent recent;

  @override
  Widget build(BuildContext context) {
    final (:today, :days) = recent;
    final peak = days.fold(0, (value, day) => math.max(value, day.total));
    final locale = Localizations.localeOf(context).toString();
    final weekday = DateFormat('ccccc', locale);
    final scale = DashboardDensityScope.scaleOf(context);
    final colorScheme = context.colorScheme;
    final direct = DashboardColors.of(context).series2;
    final labelHeight =
        AppTextStyle.caption2.leading * scale + _TodayTag.verticalPadding * 2;
    final style = AppTextStyle.caption2
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    return LayoutBuilder(
      builder: (context, constraints) {
        final barHeight = math.max(
          0.0,
          constraints.maxHeight - _labelGap - labelHeight,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: _spacing,
          children: [
            for (final (index, day) in days.indexed)
              SizedBox(
                width: _width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: _labelGap,
                  children: [
                    UsageBar(
                      sum: day,
                      peak: peak,
                      height: barHeight,
                      maxWidth: _width,
                      proxy: colorScheme.primary,
                      direct: direct,
                      emptyHeight: 3,
                    ),
                    SizedBox(
                      height: labelHeight,
                      child: Center(
                        child: OverflowBox(
                          minWidth: 0,
                          maxWidth: _width + _spacing,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: index == days.length - 1
                                ? Text(
                                    context.appLocalizations.usageTodayNarrow,
                                    style: AppTextStyle.caption2.of(
                                      context,
                                      emphasized: true,
                                    ),
                                  )
                                : Text(
                                    weekday.format(
                                      DateTime(
                                        today.year,
                                        today.month,
                                        today.day - (days.length - 1 - index),
                                      ),
                                    ),
                                    style: style,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
