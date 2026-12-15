import 'package:collection/collection.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart';

enum ConnectionStatus { all, active, failed }

extension ConnectionStatusExt on ConnectionStatus {
  bool holds(TrackerInfo trackerInfo) => switch (this) {
    ConnectionStatus.all => true,
    ConnectionStatus.active => trackerInfo.isActive,
    ConnectionStatus.failed => trackerInfo.failure != null,
  };

  String get label {
    final appLocalizations = currentAppLocalizations;
    return switch (this) {
      ConnectionStatus.all => appLocalizations.connectionsAll,
      ConnectionStatus.active => appLocalizations.connectionsActive,
      ConnectionStatus.failed => appLocalizations.connectionsFailed,
    };
  }

  String emptyLabel(AppLocalizations appLocalizations) => switch (this) {
    ConnectionStatus.all => appLocalizations.nullTip(
      appLocalizations.connections,
    ),
    ConnectionStatus.active => appLocalizations.noActiveConnections,
    ConnectionStatus.failed => appLocalizations.noFailedConnections,
  };
}

@immutable
class QuickFilterOption {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onToggle;

  const QuickFilterOption({
    required this.label,
    required this.count,
    required this.selected,
    required this.onToggle,
  });
}

@immutable
class QuickFilterGroup {
  final String title;
  final List<QuickFilterOption> options;

  const QuickFilterGroup({required this.title, required this.options});
}

/// A list's filters: one of [statuses], the first keeping all, values of the
/// facets, and conditions; one field's widen each other, fields narrow.
class ConditionFilterController<T extends Object, S extends Enum>
    extends RecordFilterController<T> {
  final _counted = ValueNotifier(0);

  final List<S> statuses;
  final List<RecordField<T>> fields;
  final String Function(S status) labelOf;
  final bool Function(S status, T item) _statusHolds;
  final String Function(String count) showsText;
  final String Function(String field) valuesInText;
  final String Function() _conditionTip;
  final RecordField<T>? Function(RecordFacetKind kind)? _fieldOf;
  final Iterable<String> Function(RecordField<T> field, T item)?
  _suggestedValuesOf;
  final List<QuickFilterGroup> Function(
    ConditionFilterController<T, S> controller,
    List<T> items,
  )?
  _quickGroupsOf;
  late S _status = statuses.first;
  var _conditions = <RecordCondition<T>>[];
  var _statusCounts = <S, int>{};
  List<T> Function() _offered = () => const [];

  ConditionFilterController({
    required super.facets,
    required this.statuses,
    required this.fields,
    required this.labelOf,
    required bool Function(S status, T item) statusHolds,
    required this.showsText,
    required this.valuesInText,
    required String Function() conditionTip,
    RecordField<T>? Function(RecordFacetKind kind)? fieldOf,
    Iterable<String> Function(RecordField<T> field, T item)? suggestedValuesOf,
    List<QuickFilterGroup> Function(
      ConditionFilterController<T, S> controller,
      List<T> items,
    )?
    quickGroupsOf,
  }) : _statusHolds = statusHolds,
       _conditionTip = conditionTip,
       _fieldOf = fieldOf,
       _suggestedValuesOf = suggestedValuesOf,
       _quickGroupsOf = quickGroupsOf;

  bool statusHolds(S status, T item) => _statusHolds(status, item);

  String get conditionTip => _conditionTip();

  /// The field a facet's value widens, as an equals condition on it would.
  RecordField<T>? fieldOf(RecordFacetKind kind) => _fieldOf?.call(kind);

  /// The values of [field] a draft suggests, which may be fewer than match.
  Iterable<String> suggestedValuesOf(RecordField<T> field, T item) =>
      _suggestedValuesOf?.call(field, item) ?? field.valuesOf(item);

  RecordFilterProps get props => RecordFilterProps(
    status: _status.name,
    conditions: [
      for (final condition in _conditions)
        ConditionProps(
          field: condition.field.name,
          value: condition.value,
          excludes: condition.excludes,
          match: condition.match,
        ),
    ],
    facets: [
      for (final filter in filters)
        FacetProps(kind: filter.kind, value: filter.value),
    ],
  );

  void restore(RecordFilterProps props) {
    _status = statuses.asNameMap()[props.status] ?? statuses.first;
    final fieldNamed = fields.asNameMap();
    _conditions = [
      for (final saved in props.conditions)
        if (fieldNamed[saved.field] case final field?)
          RecordCondition(
            field,
            saved.value,
            excludes: saved.excludes,
            match: saved.match,
          ),
    ];
    replaceAll([
      for (final saved in props.facets) RecordFilter(saved.kind, saved.value),
    ]);
  }

  S get status => _status;

  set status(S status) {
    if (status == _status) {
      return;
    }
    _status = status;
    notifyListeners();
  }

  @override
  bool get isFiltering => narrowsPastStatus || _status != statuses.first;

  /// A status alone gets the list's own empty state rather than a search's.
  bool get narrowsPastStatus => super.isFiltering || _conditions.isNotEmpty;

  List<RecordCondition<T>> get conditions => _conditions;

  void addCondition(RecordCondition<T> condition) {
    if (_conditions.contains(condition)) {
      return;
    }
    _conditions = [..._conditions, condition];
    notifyListeners();
  }

  /// Lets [condition] alone through for its field, keeping what excludes.
  void onlyCondition(RecordCondition<T> condition) {
    _conditions = [
      for (final kept in _conditions)
        if (kept.excludes || kept.field != condition.field) kept,
      condition,
    ];
    notifyListeners();
  }

  void removeCondition(RecordCondition<T> condition) {
    _conditions = [..._conditions]..remove(condition);
    notifyListeners();
  }

  void toggleCondition(RecordCondition<T> condition) {
    if (_conditions.contains(condition)) {
      removeCondition(condition);
    } else {
      addCondition(condition);
    }
  }

  List<QuickFilterGroup> quickGroups() {
    final builder = _quickGroupsOf;
    if (builder == null) {
      return const [];
    }
    final items = [
      for (final item in _offered())
        if (statusHolds(_status, item)) item,
    ];
    return [
      for (final group in builder(this, items))
        if (group.options.isNotEmpty) group,
    ];
  }

  QuickFilterGroup facetQuickGroup(
    RecordFacetKind kind, {
    required String title,
    required List<T> items,
    int? limit,
    Iterable<String> Function(T item)? valuesOf,
    bool Function(String value)? exclude,
  }) {
    final facet = facetOf(kind);
    if (facet == null) {
      return QuickFilterGroup(title: title, options: const []);
    }
    final field = fieldOf(kind);
    final selected = <String>{
      for (final filter in filters)
        if (filter.kind == kind) filter.value,
      if (field != null)
        for (final condition in _conditions)
          if (!condition.excludes &&
              condition.field == field &&
              condition.match == ConditionMatch.equals)
            condition.value,
    };
    final counts = <String, int>{};
    final reader = valuesOf ?? facet.valuesOf;
    for (final item in items) {
      for (final value in reader(item).toSet()) {
        if (value.isEmpty) {
          continue;
        }
        if (exclude != null && exclude(value) && !selected.contains(value)) {
          continue;
        }
        counts[value] = (counts[value] ?? 0) + 1;
      }
    }
    final values = _rankQuickValues(
      counts: counts,
      selected: selected,
      order: facet.order,
      labelOf: facet.label,
      limit: limit,
    );
    return QuickFilterGroup(
      title: title,
      options: [
        for (final value in values)
          QuickFilterOption(
            label: facet.label(value),
            count: counts[value] ?? 0,
            selected: selected.contains(value),
            onToggle: () => _toggleFacetOrEquals(kind, field, value),
          ),
      ],
    );
  }

  QuickFilterGroup fieldQuickGroup(
    RecordField<T> field, {
    required List<T> items,
    int limit = 5,
    bool Function(String value)? exclude,
  }) {
    final selected = <String>{
      for (final condition in _conditions)
        if (!condition.excludes &&
            condition.field == field &&
            condition.match == ConditionMatch.equals)
          condition.value,
    };
    final counts = <String, int>{};
    for (final item in items) {
      for (final value in suggestedValuesOf(field, item).toSet()) {
        if (value.isEmpty) {
          continue;
        }
        if (exclude != null && exclude(value) && !selected.contains(value)) {
          continue;
        }
        counts[value] = (counts[value] ?? 0) + 1;
      }
    }
    final values = _rankQuickValues(
      counts: counts,
      selected: selected,
      order: const [],
      labelOf: (value) => value,
      limit: limit,
    );
    return QuickFilterGroup(
      title: field.label,
      options: [
        for (final value in values)
          QuickFilterOption(
            label: value,
            count: counts[value] ?? 0,
            selected: selected.contains(value),
            onToggle: () => toggleCondition(
              RecordCondition(field, value, match: ConditionMatch.equals),
            ),
          ),
      ],
    );
  }

  void _toggleFacetOrEquals(
    RecordFacetKind kind,
    RecordField<T>? field,
    String value,
  ) {
    final filter = RecordFilter(kind, value);
    final equals = field == null
        ? null
        : RecordCondition(field, value, match: ConditionMatch.equals);
    final hasFilter = filters.contains(filter);
    final hasEquals = equals != null && _conditions.contains(equals);
    if (hasFilter || hasEquals) {
      if (hasFilter) {
        remove(filter);
      }
      if (hasEquals) {
        removeCondition(equals);
      }
      return;
    }
    add(filter);
  }

  static List<String> _rankQuickValues({
    required Map<String, int> counts,
    required Set<String> selected,
    required List<String> order,
    required String Function(String value) labelOf,
    required int? limit,
  }) {
    final present = counts.keys.toList();
    int compare(String a, String b) {
      if (order.isNotEmpty) {
        final rankA = order.indexOf(a);
        final rankB = order.indexOf(b);
        final orderedA = rankA < 0 ? order.length : rankA;
        final orderedB = rankB < 0 ? order.length : rankB;
        if (orderedA != orderedB) {
          return orderedA - orderedB;
        }
      }
      final byCount = (counts[b] ?? 0) - (counts[a] ?? 0);
      if (byCount != 0) {
        return byCount;
      }
      return labelOf(a).toLowerCase().compareTo(labelOf(b).toLowerCase());
    }

    present.sort(compare);
    final kept = limit == null ? present : present.take(limit).toList();
    final merged = {...kept, ...selected}.toList();
    if (order.isNotEmpty) {
      merged.sort(compare);
    }
    return merged;
  }

  void replace(Object previous, RecordCondition<T> next) {
    if (previous is RecordFilter) {
      remove(previous);
      addCondition(next);
      return;
    }
    final index = _conditions.indexOf(previous as RecordCondition<T>);
    if (index < 0 || _conditions.contains(next)) {
      removeCondition(previous);
      addCondition(next);
      return;
    }
    _conditions = [..._conditions]..[index] = next;
    notifyListeners();
  }

  /// Narrows [kind] to [value], dropping the conditions that widened it.
  void only(RecordFacetKind kind, String value) {
    final field = fieldOf(kind);
    _conditions = [
      for (final condition in _conditions)
        if (condition.excludes || condition.field != field) condition,
    ];
    clear(kind);
    add(RecordFilter(kind, value));
    notifyListeners();
  }

  void clearConditions() {
    _conditions = [];
    for (final filter in [...filters]) {
      remove(filter);
    }
    notifyListeners();
  }

  /// Notifies as the counts [offer] takes change.
  Listenable get counted => _counted;

  int countOf(S status) => _statusCounts[status] ?? 0;

  List<String> selectedOf(RecordFacetKind kind) => [
    for (final filter in filters)
      if (filter.kind == kind) filter.value,
  ];

  void clear(RecordFacetKind kind) {
    for (final filter in [...filters]) {
      if (filter.kind == kind) {
        remove(filter);
      }
    }
  }

  @override
  List<T> apply(List<T> items) {
    final shows = this.shows;
    return shows == null ? items : items.where(shows).toList();
  }

  bool Function(T item)? get shows {
    final matches = _matcherOf(_conditions, filters);
    final status = _status;
    if (status == statuses.first && matches == null) {
      return null;
    }
    return (item) => statusHolds(status, item) && (matches?.call(item) ?? true);
  }

  FieldDraft<T> draftOn(RecordField<T> field, {Object? replacing}) {
    final (:excluding, :rows) = _rowsOf(
      [
        for (final condition in _conditions)
          if (condition != replacing) condition,
      ],
      [
        for (final filter in filters)
          if (filter != replacing) filter,
      ],
    );
    final row = rows.remove(field);
    final holdsOthers = conditionsMatcher(excluding, rows.values);
    final groups = <String, _DraftGroup<T>>{};
    final valueCounts = <String, int>{};
    for (final item in _offered()) {
      for (final value in suggestedValuesOf(field, item)) {
        if (value.isNotEmpty) {
          valueCounts[value] = (valueCounts[value] ?? 0) + 1;
        }
      }
      if (!statusHolds(_status, item) || !holdsOthers(item)) {
        continue;
      }
      final group = groups[field.valuesOf(item).join('\u0000')] ??= _DraftGroup(
        item,
      );
      if (row == null || row.any((holds) => holds(item))) {
        group.inRow++;
      } else {
        group.outOfRow++;
      }
    }
    return FieldDraft._(
      groups: groups.values.toList(),
      widens: row != null,
      values: [
        for (final entry in valueCounts.entries.sorted(
          (a, b) => b.value - a.value,
        ))
          (entry.key, entry.key.toLowerCase(), entry.value),
      ],
    );
  }

  bool Function(T)? _matcherOf(
    List<RecordCondition<T>> conditions,
    List<RecordFilter> filters,
  ) {
    if (conditions.isEmpty && filters.isEmpty) {
      return null;
    }
    final (:excluding, :rows) = _rowsOf(conditions, filters);
    return conditionsMatcher(excluding, rows.values);
  }

  ConditionRows<T> _rowsOf(
    List<RecordCondition<T>> conditions,
    List<RecordFilter> filters,
  ) {
    final (:excluding, :rows) = conditionRows(conditions);
    for (final filter in filters) {
      final facet = facetOf(filter.kind);
      if (facet != null) {
        (rows[fieldOf(filter.kind) ?? filter.kind] ??= []).add(
          (item) => facet.valuesOf(item).contains(filter.value),
        );
      }
    }
    return (excluding: excluding, rows: rows);
  }

  /// Counts the statuses only: a page filtered by conditions reads no facet
  /// options, which would cost a pass over every item on each refresh.
  @override
  void offer(Iterable<T> items) {
    final offered = items is List<T> ? items : items.toList();
    final statusCounts = {for (final status in statuses) status: 0};
    for (final item in offered) {
      for (final status in statuses) {
        if (statusHolds(status, item)) {
          statusCounts[status] = statusCounts[status]! + 1;
        }
      }
    }
    offerCounts(statusCounts, () => offered);
  }

  /// [items] is read only when a draft needs them.
  void offerCounts(Map<S, int> statusCounts, List<T> Function() items) {
    _offered = items;
    if (MapEquality<S, int>().equals(statusCounts, _statusCounts)) {
      return;
    }
    _statusCounts = statusCounts;
    _counted.value++;
  }

  @override
  void dispose() {
    _counted.dispose();
    super.dispose();
  }
}

extension ConnectionOrderExt on ConnectionOrder {
  String label(AppLocalizations appLocalizations) => switch (this) {
    ConnectionOrder.time => appLocalizations.time,
    ConnectionOrder.total => appLocalizations.totalTraffic,
    ConnectionOrder.speed => appLocalizations.speed,
  };
}

bool _isBuiltinRouteTerminal(String value) {
  final upper = value.toUpperCase();
  return upper == 'DIRECT' || upper == 'REJECT' || upper == 'REJECT-DROP';
}

class ConnectionFilterController
    extends ConditionFilterController<TrackerInfo, ConnectionStatus> {
  var _order = ConnectionOrder.time;

  ConnectionFilterController()
    : super(
        facets: trackerInfoFacets,
        statuses: ConnectionStatus.values,
        fields: ConnectionField.values,
        labelOf: (status) => status.label,
        statusHolds: (status, item) => status.holds(item),
        showsText: (count) => currentAppLocalizations.conditionShows(count),
        valuesInText: (field) =>
            currentAppLocalizations.conditionValuesIn(field),
        conditionTip: () => currentAppLocalizations.conditionTip,
        fieldOf: (kind) => switch (kind) {
          RecordFacetKind.app => ConnectionField.app,
          RecordFacetKind.proxy => ConnectionField.exit,
          RecordFacetKind.rule => ConnectionField.rule,
          RecordFacetKind.network => ConnectionField.net,
          _ => null,
        },
        suggestedValuesOf: (field, item) => switch (field) {
          ConnectionField.host => [
            item.metadata.host.isNotEmpty ? item.metadata.host : item.title,
          ],
          ConnectionField.app => [item.metadata.process],
          ConnectionField.ip => [item.metadata.destinationIP],
          _ => field.valuesOf(item),
        },
        quickGroupsOf: (controller, items) => [
          controller.facetQuickGroup(
            RecordFacetKind.route,
            title: currentAppLocalizations.connectionRoute,
            items: items,
          ),
          controller.facetQuickGroup(
            RecordFacetKind.app,
            title: ConnectionField.app.label,
            items: items,
            limit: 6,
          ),
          controller.facetQuickGroup(
            RecordFacetKind.proxy,
            title: ConnectionField.exit.label,
            items: items,
            limit: 5,
            valuesOf: (item) => [?item.chains.firstOrNull],
            exclude: _isBuiltinRouteTerminal,
          ),
          controller.facetQuickGroup(
            RecordFacetKind.network,
            title: ConnectionField.net.label,
            items: items,
            limit: 4,
          ),
        ],
      );

  @override
  RecordFilterProps get props => super.props.copyWith(order: _order);

  @override
  void restore(RecordFilterProps props) {
    _order = props.order;
    super.restore(props);
  }

  bool get mergesRepeats => status == ConnectionStatus.failed;

  /// Failed rows carry no traffic, so they keep to time.
  List<ConnectionOrder> get orders => switch (status) {
    ConnectionStatus.all => const [ConnectionOrder.time, ConnectionOrder.total],
    ConnectionStatus.active => ConnectionOrder.values,
    ConnectionStatus.failed => const [],
  };

  set order(ConnectionOrder order) {
    if (order == _order) {
      return;
    }
    _order = order;
    notifyListeners();
  }

  ConnectionOrder get shownOrder => switch ((status, _order)) {
    (ConnectionStatus.failed, _) => ConnectionOrder.time,
    (ConnectionStatus.all, ConnectionOrder.speed) => ConnectionOrder.total,
    (_, final order) => order,
  };
}

ConnectionFilterController connectionFilters() => ConnectionFilterController();

Object trackerRepeatKeyOf(TrackerInfo trackerInfo) {
  final metadata = trackerInfo.metadata;
  return (
    trackerInfo.failure?.kind,
    metadata.network,
    trackerInfo.title,
    metadata.destinationPort,
    metadata.process,
  );
}

class _DraftGroup<T> {
  final T sample;
  var inRow = 0;
  var outOfRow = 0;

  _DraftGroup(this.sample);
}

/// The items that pass all but one field's row, grouped by what they hold in
/// that field, so that a draft is matched once per distinct value.
class FieldDraft<T extends Object> {
  final List<_DraftGroup<T>> _groups;
  final bool _widens;
  final List<(String, String, int)> _values;

  FieldDraft._({
    required List<_DraftGroup<T>> groups,
    required bool widens,
    required List<(String, String, int)> values,
  }) : _groups = groups,
       _widens = widens,
       _values = values;

  int get shown => _groups.fold(0, (count, group) => count + group.inRow);

  int countWith(RecordCondition<T> draft) {
    var count = 0;
    for (final group in _groups) {
      final holds = draft.holds(group.sample);
      if (draft.excludes) {
        count += holds ? 0 : group.inRow;
      } else if (_widens) {
        count += group.inRow + (holds ? group.outOfRow : 0);
      } else {
        count += holds ? group.inRow : 0;
      }
    }
    return count;
  }

  /// The values the field holds most, those holding [text] if any.
  List<(String, int)> suggestionsOf(String text, {int limit = 4}) {
    final needle = text.trim().toLowerCase();
    final found = <(String, int)>[];
    for (final (value, lower, count) in _values) {
      if (lower.contains(needle)) {
        found.add((value, count));
        if (found.length == limit) {
          break;
        }
      }
    }
    return found;
  }
}
