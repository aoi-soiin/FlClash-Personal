import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/usage_period.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/usage.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'usage_all.dart';
import 'usage_detail.dart';
import 'usage_summary.dart';

bool get _androidStyle =>
    system.isAndroid || const bool.fromEnvironment('ANDROID_DASHBOARD_PREVIEW');

const _dimensions = [
  UsageDimension.app,
  UsageDimension.domain,
  UsageDimension.node,
];

typedef _Shown = ({
  UsageRange range,
  int? selected,
  int from,
  int to,
  List<UsageSum> bars,
  Map<UsageDimension, UsageTop> tops,
});

void showUsageSheet(BuildContext context) {
  showNestedSheet<void>(context, builder: (_) => const UsageView());
}

void turnOnUsage(WidgetRef ref) {
  ref
      .read(appSettingProvider.notifier)
      .update((state) => state.copyWith(trafficStatistics: true));
}

class UsagePeriodPicker extends StatelessWidget {
  const UsagePeriodPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final UsagePeriod value;
  final ValueChanged<UsagePeriod> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final segments = [
      (UsagePeriod.day, compact ? l.usageToday : l.usageDay),
      (UsagePeriod.week, compact ? l.usageThisWeek : l.usageWeek),
      (UsagePeriod.month, compact ? l.usageThisMonth : l.usageMonth),
    ];
    return compact || _androidStyle
        ? GlassSegmentedSlider<UsagePeriod>(
            height: compact ? 34 : viewSwitcherHeight,
            labelStyle: compact
                ? AppTextStyle.footnote.of(context, emphasized: true)
                : null,
            options: [
              for (final (value, label) in segments)
                GlassSegmentedOption(value: value, label: label),
            ],
            value: value,
            onChanged: onChanged,
          )
        : SegmentedControl<UsagePeriod>(
            segments: segments,
            value: value,
            onChanged: onChanged,
          );
  }
}

class UsageView extends ConsumerStatefulWidget {
  const UsageView({super.key});

  @override
  ConsumerState<UsageView> createState() => _UsageViewState();
}

class _UsageViewState extends ConsumerState<UsageView>
    with WidgetsBindingObserver, ActivePollingMixin<UsageView> {
  static const _columnsFrom = 840.0;
  static const _periodsWidth = 300.0;

  late final ScrollController _controller;
  late var _period = ref.read(appSettingProvider).usagePeriod;
  var _dimension = UsageDimension.app;
  var _focus = UsageTrafficFocus.all;
  var _offset = 0;
  var _today = _currentDay();
  int? _selected;
  _Shown? _shown;

  static DateTime _currentDay() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  Duration get pollInterval => const Duration(minutes: 1);

  // Only on showing the page: the minute's take that follows is the app's, and
  // on Android the service's.
  @override
  void didStartPolling() {
    unawaited(ref.read(usageActionProvider.notifier).collect());
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (_currentDay() != _today) {
      setState(() {
        _today = _currentDay();
        _selected = null;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // No design library is imported to load these.
    unawaited(initializeDateFormatting());
    _controller = sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _show(UsagePeriod period, int offset) {
    setState(() {
      _period = period;
      _offset = offset;
      _selected = null;
    });
  }

  /// The last period read in full, so a switch never empties the page.
  _Shown? _read() {
    final range = UsageRange(_period, _offset, _today);
    // An hour has only its total stored, so the rankings stay on its day.
    final day = _period == UsagePeriod.day || _selected == null
        ? null
        : usageDay(range.dateOfBar(_selected!));
    final from = day ?? range.from;
    final to = day ?? range.to;
    final bars = ref.watch(usageBarsProvider(range)).value;
    final tops = {
      for (final dimension in _dimensions)
        dimension: ref.watch(
          usageTopProvider(dimension, from, to, focus: _focus),
        ),
    };
    if (bars != null &&
        tops.values.every((top) => top.hasValue || top.hasError)) {
      _shown = (
        range: range,
        selected: _selected,
        from: from,
        to: to,
        bars: bars,
        tops: {
          for (final entry in tops.entries)
            entry.key:
                entry.value.value ?? (rows: const <UsageRank>[], count: 0),
        },
      );
    }
    return _shown;
  }

  List<Widget> _items(
    _Shown shown, {
    required bool recording,
    required bool wide,
  }) {
    final l = context.appLocalizations;
    final (:range, :selected, :from, :to, :bars, :tops) = shown;
    final hour = range.period == UsagePeriod.day && selected != null;
    final note = hour ? l.usageAllDay(usageRangeTitle(context, range)) : null;
    final scope =
        note ??
        (selected == null
            ? usageRangeTitle(context, range)
            : usageBarName(context, range, selected));
    void changePeriod(UsagePeriod period) {
      _show(period, 0);
      ref
          .read(appSettingProvider.notifier)
          .update((state) => state.copyWith(usagePeriod: period));
    }

    final periods = UsagePeriodPicker(value: _period, onChanged: changePeriod);
    final sections = [
      for (final entry in tops.entries)
        if (!_androidStyle || entry.key == _dimension)
          _Ranking(
            key: ValueKey(entry.key),
            dimension: entry.key,
            top: entry.value,
            note: note,
            scope: scope,
            range: range,
            from: from,
            to: to,
            focus: _focus,
          ),
    ];
    return [
      if (!recording) ...const [_OffNotice(), SizedBox(height: 12)],
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: wide ? _periodsWidth : double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              periods,
              if (_androidStyle)
                GlassSegmentedSlider<UsageDimension>(
                  height: viewSwitcherHeight,
                  value: _dimension,
                  options: [
                    for (final dimension in _dimensions)
                      GlassSegmentedOption(
                        value: dimension,
                        label: usageDimensionTitle(context, dimension),
                      ),
                  ],
                  onChanged: (value) => setState(() => _dimension = value),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      UsageSummary(
        range: range,
        bars: bars,
        selected: selected,
        focus: _focus,
        onFocusChanged: (value) => setState(() => _focus = value),
        wide: wide,
        onSelect: (index) {
          if (range == UsageRange(_period, _offset, _today)) {
            setState(() => _selected = index);
          }
        },
        onOlder: () => _show(_period, _offset + 1),
        onNewer: _offset == 0 ? null : () => _show(_period, _offset - 1),
      ),
      if (_androidStyle) const SizedBox(height: 16),
      if (wide && !_androidStyle)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [for (final section in sections) Expanded(child: section)],
        )
      else
        ...sections,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final shown = _read();
    final recording = ref.watch(
      appSettingProvider.select((state) => state.trafficStatistics),
    );
    final history = recording ? null : ref.watch(usageRecordedProvider);
    final recorded = history == null || history.hasError ? true : history.value;
    final loading = recorded == null || (recorded && shown == null);
    return Scaffold(
      title: l.trafficUsage,
      isLoading: loading,
      body: loading
          ? const SizedBox.expand()
          : !recorded
          ? NullStatus(
              label: l.usageOff,
              description: l.usageOffDesc,
              illustration: NullStatusIllustration.usage,
              action: TonalButton(
                size: TonalButtonSize.bar,
                label: l.turnOn,
                onPressed: () => turnOnUsage(ref),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final items = _items(
                  shown!,
                  recording: recording,
                  wide: constraints.maxWidth >= _columnsFrom,
                );
                final padding = context.listInsets.page(
                  top: context.contentTopPadding,
                  bottom: 20 + context.bottomInset,
                );
                return ArrivalCacheExtentBuilder(
                  builder: (cacheExtent) => PrismListView(
                    controller: _controller,
                    scrollCacheExtent: cacheExtent,
                    itemCount: items.length,
                    itemBuilder: (_, index) => items[index],
                    padding: padding,
                  ),
                );
              },
            ),
    );
  }
}

class _OffNotice extends ConsumerWidget {
  const _OffNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    return generateGroup([
      DecorationListItem(
        title: Text(l.usageOff),
        subtitle: Text(l.usageOffNotice),
        trailing: TonalButton(
          label: l.turnOn,
          onPressed: () => turnOnUsage(ref),
        ),
      ),
    ]);
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking({
    super.key,
    required this.dimension,
    required this.top,
    required this.note,
    required this.scope,
    required this.range,
    required this.from,
    required this.to,
    required this.focus,
  });

  final UsageDimension dimension;
  final UsageTop top;
  final String? note;
  final String scope;
  final UsageRange range;
  final int from;
  final int to;
  final UsageTrafficFocus focus;

  @override
  Widget build(BuildContext context) {
    final rows = top.rows;
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    final largest = usageLargest(rows);
    final note = this.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_androidStyle && note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(note, style: context.listCaptionStyle),
          )
        else if (!_androidStyle)
          ListHeader(
            title: usageDimensionTitle(context, dimension),
            trailing: note == null
                ? null
                : Text(note, style: context.listCaptionStyle),
          ),
        generateGroup([
          for (final row in rows)
            MemoBuilder(
              inputs: [dimension, row, largest, scope, range, from, to],
              builder: (context) => UsageRankRow(
                dimension: dimension,
                rank: row,
                largest: largest,
                onTap: () => showUsageDetail(
                  context,
                  dimension: dimension,
                  name: row.name,
                  scope: scope,
                  range: range,
                  from: from,
                  to: to,
                ),
              ),
            ),
          if (top.count > rows.length) _buildAll(context),
        ]),
      ],
    );
  }

  Widget _buildAll(BuildContext context) {
    final l = context.appLocalizations;
    return DecorationListItem(
      title: Text(switch (dimension) {
        UsageDimension.app => l.usageAllApps,
        UsageDimension.domain || UsageDimension.host => l.usageAllDomains,
        UsageDimension.node => l.usageAllNodes,
      }),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text('${top.count}', style: context.listValueStyle.toTabular),
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 16,
            color: context.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
      onPressed: () => BaseNavigator.push(
        context,
        UsageAllView(
          dimension: dimension,
          scope: scope,
          range: range,
          from: from,
          to: to,
          focus: focus,
        ),
      ),
    );
  }
}

int usageLargest(List<UsageRank> rows) => rows.fold(
  1,
  (value, row) => value > row.up + row.down ? value : row.up + row.down,
);

String usageItemName(
  BuildContext context,
  WidgetRef ref,
  UsageDimension dimension,
  String name,
) {
  return usageShownName(
    context.appLocalizations,
    dimension,
    name,
    label: dimension == UsageDimension.app && name.isNotEmpty
        ? ref.watch(appLabelProvider(name)).value
        : null,
  );
}

class UsageRankRow extends ConsumerWidget {
  const UsageRankRow({
    super.key,
    required this.dimension,
    required this.rank,
    required this.largest,
    this.onTap,
  });

  final UsageDimension dimension;
  final UsageRank rank;
  final int largest;
  final VoidCallback? onTap;

  static const _verticalPadding = 11.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = rank.up + rank.down;
    final name = usageItemName(context, ref, dimension, rank.name);
    // The names folded together have no one item to open.
    final folded = rank.name.isEmpty && dimension != UsageDimension.app;
    final mark = dimension == UsageDimension.app
        ? UsageAppMark(name: rank.name, shown: name)
        : null;
    return DecorationListItem(
      minVerticalPadding: _verticalPadding,
      minHeight: mark == null
          ? null
          : math.max(
              context.listRowHeight,
              mark.visibleSize(context) + 2 * _verticalPadding,
            ),
      leading: mark,
      onPressed: folded ? null : onTap,
      title: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: folded
                  ? TextStyle(color: context.colorScheme.onSurfaceVariant)
                  : null,
            ),
          ),
          Text(
            dashboardTraffic(total),
            style: context.listValueStyle.toTabular,
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 7),
        child: _RankBar(
          key: ValueKey((dimension, rank.name)),
          total: total,
          direct: rank.direct,
          largest: largest,
        ),
      ),
    );
  }
}

class _RankBar extends StatelessWidget {
  const _RankBar({
    super.key,
    required this.total,
    required this.direct,
    required this.largest,
  });

  final int total;
  final int direct;
  final int largest;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 380);
    final colors = DashboardColors.of(context);
    final fraction = total == 0 ? 0.0 : (total / largest).clamp(0.02, 1.0);
    final proxy = total == 0 ? 0.0 : (total - direct) / total;
    return RepaintBoundary(
      child: ClipRSuperellipse(
        borderRadius: AppRadius.full,
        child: SizedBox(
          width: double.infinity,
          height: 4,
          child: ColoredBox(
            color: SurfaceLevel.inset.colorOf(context.colorScheme),
            child: AnimatedFractionallySizedBox(
              duration: duration,
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional.centerStart,
              widthFactor: fraction,
              child: ColoredBox(
                color: colors.series2,
                child: AnimatedFractionallySizedBox(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: proxy,
                  child: ColoredBox(color: context.colorScheme.primary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class UsageAppMark extends StatelessWidget implements ListLeadingSpace {
  const UsageAppMark({
    super.key,
    required this.name,
    required this.shown,
    this.size = 40,
  });

  final String name;
  final String shown;
  final double size;

  @override
  ListLeadingFit leadingFitIn(BuildContext context) =>
      ListLeadingFit.ink(appIconMarginOf(size));

  /// What the icon draws of its [size], without the margin it declares.
  double visibleSize(BuildContext context) =>
      size - 2 * leadingFitIn(context).ink;

  @override
  Widget build(BuildContext context) {
    return OwnPackageIcon(
      packageName: name,
      size: size,
      builder: (context, icon) => SizedBox.square(
        dimension: size,
        child:
            icon ??
            Center(
              child: InsetWell(
                size: appIconBodyOf(size),
                label: shown.characters.first.toUpperCase(),
                style: AppTextStyle.body.of(context, emphasized: true),
              ),
            ),
      ),
    );
  }
}
