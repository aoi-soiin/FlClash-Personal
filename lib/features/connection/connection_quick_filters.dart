part of 'connection_filters.dart';

@immutable
class QuickFilterOption {
  final String label;
  final int count;
  final bool selected;
  final bool excluded;
  final VoidCallback onToggle;
  final void Function(ConditionMatch match, bool excludes)? onApply;

  const QuickFilterOption({
    required this.label,
    required this.count,
    required this.selected,
    this.excluded = false,
    required this.onToggle,
    this.onApply,
  });
}

@immutable
class QuickFilterGroup {
  final String title;
  final List<QuickFilterOption> options;

  const QuickFilterGroup({required this.title, required this.options});
}

extension ConditionFilterQuickGroups<T extends Object, S extends Enum>
    on ConditionFilterController<T, S> {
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
          if (!condition.excludes && condition.field == field) condition.value,
    };
    final excluded = <String>{
      if (field != null)
        for (final condition in _conditions)
          if (condition.excludes && condition.field == field) condition.value,
      if (field == null && kind == RecordFacetKind.route)
        for (final condition in _conditions)
          if (condition.excludes &&
              condition.field == fieldOf(RecordFacetKind.proxy))
            if (condition.value.toUpperCase() == 'DIRECT')
              'direct'
            else if (condition.value.toUpperCase() == 'REJECT')
              'reject',
    };
    final counts = <String, int>{};
    final reader = valuesOf ?? facet.valuesOf;
    for (final item in items) {
      for (final value in reader(item).toSet()) {
        if (value.isEmpty) {
          continue;
        }
        if (exclude != null &&
            exclude(value) &&
            !selected.contains(value) &&
            !excluded.contains(value)) {
          continue;
        }
        counts[value] = (counts[value] ?? 0) + 1;
      }
    }
    final values = _rankQuickValues(
      counts: counts,
      selected: {...selected, ...excluded},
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
            excluded: excluded.contains(value),
            onToggle: () => _toggleFacetOrEquals(kind, field, value),
            onApply: (match, excludes) =>
                _applyQuickFacet(kind, field, value, match, excludes),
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
        if (!condition.excludes && condition.field == field) condition.value,
    };
    final excluded = <String>{
      for (final condition in _conditions)
        if (condition.excludes && condition.field == field) condition.value,
    };
    final counts = <String, int>{};
    for (final item in items) {
      for (final value in suggestedValuesOf(field, item).toSet()) {
        if (value.isEmpty) {
          continue;
        }
        if (exclude != null &&
            exclude(value) &&
            !selected.contains(value) &&
            !excluded.contains(value)) {
          continue;
        }
        counts[value] = (counts[value] ?? 0) + 1;
      }
    }
    final values = _rankQuickValues(
      counts: counts,
      selected: {...selected, ...excluded},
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
            excluded: excluded.contains(value),
            onToggle: () => toggleCondition(
              RecordCondition(field, value, match: ConditionMatch.equals),
            ),
            onApply: (match, excludes) => _applyQuickCondition(
              field,
              value,
              match: match,
              excludes: excludes,
            ),
          ),
      ],
    );
  }

  void _applyQuickCondition(
    RecordField<T> field,
    String value, {
    required ConditionMatch match,
    required bool excludes,
    RecordFacetKind? kind,
  }) {
    final target = RecordCondition<T>(
      field,
      value,
      match: match,
      excludes: excludes,
    );
    final filter = kind == null ? null : RecordFilter(kind, value);
    final hasTarget =
        _conditions.contains(target) ||
        (!excludes &&
            match == ConditionMatch.equals &&
            filter != null &&
            filters.contains(filter));
    if (hasTarget) {
      if (_conditions.contains(target)) {
        removeCondition(target);
      }
      if (filter != null && filters.contains(filter)) {
        remove(filter);
      }
      return;
    }
    if (filter != null && filters.contains(filter)) {
      remove(filter);
    }
    final remaining = [
      for (final condition in _conditions)
        if (!(condition.field == field && condition.value == value)) condition,
    ];
    if (remaining.length != _conditions.length) {
      _setConditions(remaining);
    }
    if (!excludes && match == ConditionMatch.equals && filter != null) {
      add(filter);
    } else {
      addCondition(target);
    }
  }

  void _applyQuickFacet(
    RecordFacetKind kind,
    RecordField<T>? field,
    String value,
    ConditionMatch match,
    bool excludes,
  ) {
    if (field != null) {
      _applyQuickCondition(
        field,
        value,
        match: match,
        excludes: excludes,
        kind: kind,
      );
      return;
    }
    if (kind == RecordFacetKind.route) {
      final exitField = fieldOf(RecordFacetKind.proxy);
      final terminal = switch (value) {
        'direct' => 'DIRECT',
        'reject' => 'REJECT',
        _ => null,
      };
      if (exitField != null && terminal != null) {
        final effectiveMatch = terminal == 'REJECT'
            ? ConditionMatch.contains
            : match;
        if (excludes) {
          final filter = RecordFilter(kind, value);
          if (filters.contains(filter)) {
            remove(filter);
          }
          _applyQuickCondition(
            exitField,
            terminal,
            match: effectiveMatch,
            excludes: true,
          );
          return;
        }
        final remaining = [
          for (final condition in _conditions)
            if (!(condition.excludes &&
                condition.field == exitField &&
                condition.value.toUpperCase() == terminal))
              condition,
        ];
        if (remaining.length != _conditions.length) {
          _setConditions(remaining);
        }
      }
    }
    _toggleFacetOrEquals(kind, field, value);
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
}

List<String> _rankQuickValues({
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
