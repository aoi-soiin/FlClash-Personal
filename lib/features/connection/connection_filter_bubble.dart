import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'connection_filters.dart';

final _grouped = NumberFormat.decimalPattern('en');
const _bubbleMaxWidth = 316.0;
const _bubbleMinWidth = 240.0;
const _bubbleMaxHeight = 480.0;
const _chipHeight = 32.0;

enum _BubbleOperator {
  contains(ConditionMatch.contains, excludes: false),
  notContains(ConditionMatch.contains, excludes: true),
  equals(ConditionMatch.equals, excludes: false),
  notEquals(ConditionMatch.equals, excludes: true);

  const _BubbleOperator(this.match, {required this.excludes});

  final ConditionMatch match;
  final bool excludes;

  String labelOf(BuildContext context) {
    final l = context.appLocalizations;
    return switch (this) {
      _BubbleOperator.contains => l.conditionContains,
      _BubbleOperator.notContains => l.conditionNotContains,
      _BubbleOperator.equals => l.conditionEquals,
      _BubbleOperator.notEquals => l.conditionNotEquals,
    };
  }
}

class FilterChipBubble<T extends Object, S extends Enum>
    extends StatefulWidget {
  final ConditionFilterController<T, S> controller;
  final VoidCallback onDone;

  const FilterChipBubble({
    super.key,
    required this.controller,
    required this.onDone,
  });

  @override
  State<FilterChipBubble<T, S>> createState() => _FilterChipBubbleState<T, S>();
}

class _FilterChipBubbleState<T extends Object, S extends Enum>
    extends State<FilterChipBubble<T, S>> {
  final _valueController = TextEditingController();
  var _operator = _BubbleOperator.equals;
  late RecordField<T>? _field = widget.controller.fields.firstOrNull;

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  void _submitCustom() {
    final field = _field;
    final value = _valueController.text.trim().replaceAll('"', '');
    if (field == null || value.isEmpty) return;
    widget.controller.addCondition(
      RecordCondition<T>(
        field,
        value,
        match: _operator.match,
        excludes: _operator.excludes,
      ),
    );
    _valueController.clear();
  }

  Widget _buildOperatorBar(BuildContext context, Color chipFill) {
    final colorScheme = context.colorScheme;
    final activeBg = _operator.excludes
        ? colorScheme.errorContainer
        : SurfaceLevel.card.colorOf(colorScheme);
    final activeFg = _operator.excludes
        ? colorScheme.onErrorContainer
        : colorScheme.primary;
    return DecoratedBox(
      decoration: ShapeDecoration(color: chipFill, shape: AppShape.full),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: SizedBox(
          height: 28,
          child: Row(
            children: [
              for (final op in _BubbleOperator.values)
                Expanded(
                  child: PressSurface(
                    fill: op == _operator ? activeBg : const Color(0x00000000),
                    shape: AppShape.full,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    onPressed: () => setState(() => _operator = op),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          op.labelOf(context),
                          maxLines: 1,
                          style: AppTextStyle.caption1
                              .of(context, emphasized: op == _operator)
                              .copyWith(
                                color: op == _operator
                                    ? activeFg
                                    : colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context, Color chipFill) {
    final fields = widget.controller.fields;
    final field = _field;
    if (fields.isEmpty || field == null) return const SizedBox.shrink();
    final colorScheme = context.colorScheme;
    return SizedBox(
      height: 34,
      child: Row(
        spacing: 6,
        children: [
          PopupAnchor(
            placement: PopupPlacement.overAnchorStart,
            targetBuilder: (open) => PressSurface(
              fill: chipFill,
              shape: AppShape.full,
              padding: const EdgeInsetsDirectional.fromSTEB(
                10,
                0,
                6,
                0,
              ).resolve(Directionality.of(context)),
              onPressed: open,
              child: SizedBox(
                height: 34,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Text(
                      field.label,
                      maxLines: 1,
                      style: AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    GlyphIcon(
                      AppGlyphs.picker,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            popupBuilder: (_) => PopupMenu(
              items: [
                for (final item in fields)
                  PopupMenuItem(
                    label: item.label,
                    checked: item == field,
                    onPressed: () => setState(() => _field = item),
                  ),
              ],
            ),
          ),
          Expanded(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: chipFill,
                shape: AppShape.full,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: TextField(
                    controller: _valueController,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitCustom(),
                    style: AppTextStyle.footnote.of(context),
                    decoration: InputDecoration.collapsed(
                      hintText: context.appLocalizations.value,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: _valueController,
            builder: (context, _) {
              final hasText = _valueController.text
                  .trim()
                  .replaceAll('"', '')
                  .isNotEmpty;
              final activeBg = _operator.excludes
                  ? colorScheme.error
                  : colorScheme.primary;
              final activeFg = _operator.excludes
                  ? colorScheme.onError
                  : colorScheme.onPrimary;
              return SizedBox.square(
                dimension: 34,
                child: PressSurface(
                  fill: hasText ? activeBg : chipFill,
                  shape: AppShape.circle,
                  onPressed: hasText ? _submitCustom : null,
                  child: Center(
                    child: GlyphIcon(
                      AppGlyphs.add,
                      size: 16,
                      color: hasText
                          ? activeFg
                          : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildGroups(
    BuildContext context,
    List<QuickFilterGroup> groups,
    Color chipFill,
  ) {
    final colorScheme = context.colorScheme;
    final sectionStyle = AppTextStyle.caption1
        .of(context, emphasized: true)
        .copyWith(color: colorScheme.onSurfaceVariant);
    if (groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          widget.controller.conditionTip,
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: colorScheme.onSurfaceVariant),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final group in groups)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 7,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  group.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sectionStyle,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final option in group.options)
                    _QuickFilterChip(
                      option: option,
                      unselectedFill: chipFill,
                      onPressed: () {
                        final apply = option.onApply;
                        if (apply != null) {
                          apply(_operator.match, _operator.excludes);
                        } else {
                          option.onToggle();
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;
    final width = math.min(
      _bubbleMaxWidth,
      math.max(_bubbleMinWidth, media.width - 32),
    );
    final maxHeight = math.min(
      _bubbleMaxHeight,
      math.max(
        220.0,
        math.min(media.height * 0.65, media.height - insetBottom - 120),
      ),
    );
    final colorScheme = context.colorScheme;
    final appLocalizations = context.appLocalizations;
    final glass = LiquidGlassScope.of(context);
    final chipFill = glass
        ? glassFillOf(colorScheme)
        : context.raisedSurfaceLevel.colorOf(colorScheme);

    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: maxHeight,
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.controller,
          widget.controller.counted,
        ]),
        builder: (context, _) {
          final groups = widget.controller.quickGroups();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    _buildOperatorBar(context, chipFill),
                    if (widget.controller.fields.isNotEmpty)
                      _buildComposer(context, chipFill),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1),
              Flexible(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: _buildGroups(context, groups, chipFill),
                ),
              ),
              const Divider(height: 1, thickness: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    if (widget.controller.narrowsPastStatus)
                      _BubbleActionChip(
                        label: appLocalizations.reset,
                        fill: const Color(0x00000000),
                        foreground: colorScheme.error,
                        onPressed: widget.controller.clearConditions,
                      ),
                    _BubbleActionChip(
                      label: appLocalizations.done,
                      fill: chipFill,
                      foreground: colorScheme.onSurface,
                      onPressed: widget.onDone,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QuickFilterChip extends StatelessWidget {
  final QuickFilterOption option;
  final Color unselectedFill;
  final VoidCallback onPressed;

  const _QuickFilterChip({
    required this.option,
    required this.unselectedFill,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final excluded = option.excluded;
    final selected = option.selected;
    final active = excluded || selected;
    final fill = excluded
        ? colorScheme.error
        : selected
        ? colorScheme.primary
        : unselectedFill;
    final foreground = excluded
        ? colorScheme.onError
        : selected
        ? colorScheme.onPrimary
        : colorScheme.onSurface;
    final countColor = active
        ? foreground.withValues(alpha: 0.78)
        : colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: active,
      child: SizedBox(
        height: _chipHeight,
        child: PressSurface(
          fill: fill,
          inkColor: foreground,
          shape: AppShape.full,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          onPressed: onPressed,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: active)
                      .copyWith(color: foreground),
                ),
              ),
              Text(
                _grouped.format(option.count),
                maxLines: 1,
                style: AppTextStyle.caption1
                    .of(context)
                    .toTabular
                    .copyWith(color: countColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BubbleActionChip extends StatelessWidget {
  final String label;
  final Color fill;
  final Color foreground;
  final VoidCallback onPressed;

  const _BubbleActionChip({
    required this.label,
    required this.fill,
    required this.foreground,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _chipHeight,
      child: PressSurface(
        fill: fill,
        inkColor: foreground,
        shape: AppShape.full,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        onPressed: onPressed,
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            style: AppTextStyle.footnote
                .of(context, emphasized: true)
                .copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}

/// Keeps the resting bubble surface off while AnchoredPopupRoute paints its
/// morphing platter, avoiding double glass during open and close.
class FilterBubbleShell extends StatefulWidget {
  final Widget child;

  const FilterBubbleShell({super.key, required this.child});

  @override
  State<FilterBubbleShell> createState() => _FilterBubbleShellState();
}

class _FilterBubbleShellState extends State<FilterBubbleShell> {
  Animation<double>? _animation;
  var _bare = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of(context)?.animation;
    if (next == _animation) {
      return;
    }
    _animation
      ?..removeListener(_syncBare)
      ..removeStatusListener(_handleStatus);
    _animation = next;
    next
      ?..addListener(_syncBare)
      ..addStatusListener(_handleStatus);
    _bare = _isBare(next);
  }

  @override
  void dispose() {
    _animation
      ?..removeListener(_syncBare)
      ..removeStatusListener(_handleStatus);
    super.dispose();
  }

  bool _isBare(Animation<double>? animation) {
    if (animation == null) {
      return false;
    }
    return animation.status == AnimationStatus.reverse ||
        !animation.isCompleted;
  }

  void _handleStatus(AnimationStatus _) => _syncBare();

  void _syncBare() {
    final bare = _isBare(_animation);
    if (bare != _bare && mounted) {
      setState(() => _bare = bare);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glass = LiquidGlassScope.of(context)
        ? LiquidGlassStyle.menu(colorScheme)
        : null;
    final rim = glass == null ? null : LiquidGlassRim.menu(colorScheme);
    final fill = SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme);
    return _FilterBubbleSurface(
      fill: fill,
      shadows: menuShadows(colorScheme),
      glass: glass,
      rim: rim,
      bare: _bare,
      child: Surface.transparent(child: widget.child),
    );
  }
}

class _FilterBubbleSurface extends SingleChildRenderObjectWidget {
  final Color fill;
  final List<BoxShadow> shadows;
  final LiquidGlassStyle? glass;
  final LiquidGlassRim? rim;
  final bool bare;

  const _FilterBubbleSurface({
    required this.fill,
    required this.shadows,
    required this.glass,
    required this.rim,
    required this.bare,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFilterBubbleSurface(
        fill: fill,
        shadows: shadows,
        glass: glass,
        rim: rim,
        bare: bare,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderFilterBubbleSurface renderObject,
  ) {
    renderObject
      ..fill = fill
      ..shadows = shadows
      ..glass = glass
      ..rim = rim
      ..bare = bare;
  }
}

class _RenderFilterBubbleSurface extends RenderProxyBox {
  _RenderFilterBubbleSurface({
    required Color fill,
    required List<BoxShadow> shadows,
    required LiquidGlassStyle? glass,
    required LiquidGlassRim? rim,
    required bool bare,
  }) : _fill = fill,
       _shadows = shadows,
       _glass = glass,
       _rim = rim,
       _bare = bare;

  late final _pane = LiquidGlassPane(markNeedsPaint);
  final _clip = LayerHandle<ClipPathLayer>();

  Color _fill;
  set fill(Color value) {
    if (value == _fill) {
      return;
    }
    _fill = value;
    markNeedsPaint();
  }

  List<BoxShadow> _shadows;
  set shadows(List<BoxShadow> value) {
    if (listEquals(value, _shadows)) {
      return;
    }
    _shadows = value;
    markNeedsPaint();
  }

  LiquidGlassStyle? _glass;
  set glass(LiquidGlassStyle? value) {
    if (value == _glass) {
      return;
    }
    if ((value == null) != (_glass == null)) {
      markNeedsCompositingBitsUpdate();
    }
    _glass = value;
    markNeedsPaint();
  }

  LiquidGlassRim? _rim;
  set rim(LiquidGlassRim? value) {
    if (value == _rim) {
      return;
    }
    _rim = value;
    markNeedsPaint();
  }

  bool _bare;
  set bare(bool value) {
    if (value == _bare) {
      return;
    }
    _bare = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _glass != null;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void dispose() {
    _pane.dispose();
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final rect = Offset.zero & size;
    if (child == null || rect.isEmpty) {
      _pane.clear();
      _clip.layer = null;
      return;
    }
    final shape = AppShape.xl.getOuterPath(rect);
    final glass = _glass;
    if (glass == null) {
      _pane.clear();
      final canvas = context.canvas;
      for (final shadow in _shadows) {
        canvas.drawRSuperellipse(
          AppRadius.xl.toRSuperellipse(rect.shift(offset + shadow.offset)),
          shadow.toPaint(),
        );
      }
      canvas.drawPath(shape.shift(offset), Paint()..color = _fill);
    } else if (_bare) {
      _pane.clear();
    } else {
      final shifted = rect.shift(offset);
      _pane.paint(
        context,
        shifted,
        shape: LiquidGlassCorners(AppRadius.xl, shadows: _shadows, rim: _rim),
        style: glass,
        hold: shifted,
      );
      _rim?.paintLine(context.canvas, shifted, AppCorner.xl);
    }
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      rect,
      shape,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
  }
}
