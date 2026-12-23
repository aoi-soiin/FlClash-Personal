import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/models/usage_period.dart';
import 'package:fl_clash/providers/usage.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'usage.dart';
import 'usage_detail.dart';
import 'usage_summary.dart';

class UsageAllView extends ConsumerStatefulWidget {
  const UsageAllView({
    super.key,
    required this.dimension,
    required this.scope,
    required this.range,
    required this.from,
    required this.to,
    this.focus = UsageTrafficFocus.all,
  });

  final UsageDimension dimension;
  final String scope;
  final UsageRange range;
  final int from;
  final int to;
  final UsageTrafficFocus focus;

  @override
  ConsumerState<UsageAllView> createState() => _UsageAllViewState();
}

class _UsageAllViewState extends ConsumerState<UsageAllView> {
  static const _searchDelay = Duration(milliseconds: 250);

  var _query = '';
  Timer? _searching;
  UsageAll? _shown;

  void _onSearch(String query) {
    _searching?.cancel();
    _searching = Timer(_searchDelay, () => setState(() => _query = query));
  }

  @override
  void dispose() {
    _searching?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      usageAllProvider(
        widget.dimension,
        widget.from,
        widget.to,
        _query,
        focus: widget.focus,
      ),
    );
    final error = state.error;
    // A new query's first read keeps the last list up until it lands.
    final all = _shown = error == null ? state.value ?? _shown : null;
    final total = ref.watch(usageTotalProvider(widget.from, widget.to)).value;
    return Scaffold(
      title: usageDimensionTitle(context, widget.dimension),
      searchState: AppBarSearchState(onSearch: _onSearch),
      body: NullStatusSwitcher(
        isLoading: all == null && error == null,
        isEmpty: all != null && all.rows.isEmpty,
        isSearching: _query.isNotEmpty,
        nullStatus: NullStatus(
          label: context.appLocalizations.noData,
          illustration: NullStatusIllustration.data,
        ),
        child: error != null
            ? NullStatus(
                label: context.appLocalizations.error,
                description: '$error',
                illustration: NullStatusIllustration.error,
              )
            : all == null
            ? const SizedBox.shrink()
            : _List(
                dimension: widget.dimension,
                scope: widget.scope,
                range: widget.range,
                from: widget.from,
                to: widget.to,
                focus: widget.focus,
                total: total,
                all: all,
              ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.dimension,
    required this.scope,
    required this.range,
    required this.from,
    required this.to,
    required this.focus,
    required this.total,
    required this.all,
  });

  final UsageDimension dimension;
  final String scope;
  final UsageRange range;
  final int from;
  final int to;
  final UsageTrafficFocus focus;
  final UsageSum? total;
  final UsageAll all;

  @override
  Widget build(BuildContext context) {
    final rows = all.rows;
    final largest = usageLargest(rows);
    final total = this.total?.focused(focus);
    final focusLabel = usageFocusLabel(context, focus);
    final content = SliverSections(
      bottom: 20,
      slivers: [
        generateSliverSection<UsageRank>(
          title: focusLabel == null ? scope : '$scope · $focusLabel',
          trailing: total == null
              ? null
              : Text(
                  dashboardTraffic(total.total),
                  style: context.listCaptionStyle.toTabular,
                ),
          items: rows,
          itemBuilder: (row) => UsageRankRow(
            key: ValueKey(row.name),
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
        if (all.more)
          SliverToBoxAdapter(
            child: ListFooter(
              text: context.appLocalizations.usageLargestShown(usageAllLimit),
              last: true,
            ),
          ),
      ],
    );
    return CustomScrollView(slivers: [content]);
  }
}
