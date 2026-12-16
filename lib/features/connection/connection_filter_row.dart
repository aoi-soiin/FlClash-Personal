import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/rolling_figure.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/physics.dart'
    show SpringDescription, SpringSimulation, Tolerance;
import 'package:flutter/services.dart'
    show LengthLimitingTextInputFormatter, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'connection_condition_form.dart';
import 'connection_conditions.dart';
import 'connection_filter_bubble.dart';
import 'connection_filters.dart';

final _grouped = NumberFormat.decimalPattern('en');
const _searchMaxLength = 256;

final _searchOpenSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 450),
  bounce: 0.22,
);
final _searchCloseSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 400),
  bounce: 0.18,
);

/// A list's status and filter controls, over the conditions set.
class ConditionFilterRow<T extends Object, S extends Enum>
    extends StatefulWidget {
  final ConditionFilterController<T, S> controller;

  final bool statusTabs;

  /// Off for a list that a status and its search narrow enough.
  final bool addsConditions;

  /// Beside the status, built again as it changes; null where none fits.
  final Widget? Function(BuildContext context)? order;

  final bool useFilterBubble;
  final String searchQuery;
  final ValueChanged<String>? onSearchChanged;

  const ConditionFilterRow({
    super.key,
    required this.controller,
    this.statusTabs = false,
    this.addsConditions = true,
    this.order,
    this.useFilterBubble = false,
    this.searchQuery = '',
    this.onSearchChanged,
  });

  @override
  State<ConditionFilterRow<T, S>> createState() =>
      _ConditionFilterRowState<T, S>();
}

class _ConditionFilterRowState<T extends Object, S extends Enum>
    extends State<ConditionFilterRow<T, S>>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _searchController = TextEditingController(
    text: widget.searchQuery,
  );
  late final FocusNode _searchFocusNode = FocusNode();
  late bool _searching = widget.searchQuery.isNotEmpty;
  late final AnimationController _searchAnim = AnimationController.unbounded(
    vsync: this,
    value: widget.searchQuery.isNotEmpty ? 1.0 : 0.0,
  );

  @override
  void didUpdateWidget(covariant ConditionFilterRow<T, S> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery &&
        widget.searchQuery != _searchController.text) {
      _searchController.text = widget.searchQuery;
      if (widget.searchQuery.isNotEmpty && !_searching) {
        _searching = true;
        _searchAnim.value = 1.0;
      }
    }
    if (!widget.useFilterBubble && _searching) {
      _searching = false;
      _searchAnim.value = 0.0;
    }
  }

  @override
  void dispose() {
    _searchAnim.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _animateSearch(bool open) {
    final target = open ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _searchAnim.value = target;
      return;
    }
    _searchAnim.animateWith(
      SpringSimulation(
        open ? _searchOpenSpring : _searchCloseSpring,
        _searchAnim.value,
        target,
        _searchAnim.velocity,
        tolerance: const Tolerance(distance: 0.005, velocity: 0.04),
      ),
    );
  }

  void _openSearch() {
    if (_searching) {
      return;
    }
    setState(() => _searching = true);
    _animateSearch(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searching) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _closeSearch() {
    final hadQuery = _searchController.text.isNotEmpty;
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() => _searching = false);
    _animateSearch(false);
    if (hadQuery) {
      widget.onSearchChanged?.call('');
    }
  }

  Widget _buildStatusControls(BuildContext context) {
    final order = widget.order?.call(context);
    final statusControl = widget.statusTabs
        ? _StatusTabs(controller: widget.controller)
        : _StatusMenuButton(controller: widget.controller);
    if (order == null) {
      return statusControl;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Flexible(child: statusControl),
        order,
      ],
    );
  }

  Widget _buildLegacyRow(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 8,
      children: [
        Flexible(child: _buildStatusControls(context)),
        if (widget.addsConditions)
          TonalButtonTheme(
            size: TonalButtonSize.section,
            child: AppBarActionButton(
              data: IconButtonData(
                glyph: AppGlyphs.add,
                tooltip: context.appLocalizations.addCondition,
                onPressed: () => showConditionDialog<T>(
                  context,
                  controller: widget.controller,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBubbleRow(BuildContext context) {
    final onSearchChanged = widget.onSearchChanged;
    final statusControls = _buildStatusControls(context);
    if (onSearchChanged == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 8,
        children: [
          Flexible(child: statusControls),
          if (widget.addsConditions)
            _FilterBubbleButton<T, S>(controller: widget.controller),
        ],
      );
    }
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: SizedBox(
            height: TonalButtonSize.section.button,
            child: LayoutBuilder(
              builder: (context, constraints) => _MorphingSearchHeader(
                maxWidth: constraints.maxWidth,
                animation: _searchAnim,
                searching: _searching,
                statusButton: statusControls,
                searchController: _searchController,
                searchFocusNode: _searchFocusNode,
                onOpenSearch: _openSearch,
                onSearchChanged: onSearchChanged,
                onCloseSearch: _closeSearch,
              ),
            ),
          ),
        ),
        if (widget.addsConditions)
          _FilterBubbleButton<T, S>(controller: widget.controller),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => Padding(
        padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            widget.useFilterBubble
                ? _buildBubbleRow(context)
                : _buildLegacyRow(context),
            if (widget.addsConditions &&
                ConditionBlock.showsFor(widget.controller))
              ConditionBlock<T>(controller: widget.controller),
          ],
        ),
      ),
    );
  }
}

Widget? connectionOrderButton(
  BuildContext context,
  ConnectionFilterController controller,
) {
  if (controller.orders.isEmpty) {
    return null;
  }
  final appLocalizations = context.appLocalizations;
  return _PickerButton(
    label: controller.shownOrder.label(appLocalizations),
    semanticsLabel: appLocalizations.sort,
    menu: controller,
    items: () => [
      for (final order in controller.orders)
        PopupMenuItem(
          label: order.label(appLocalizations),
          checked: order == controller.shownOrder,
          onPressed: () => controller.order = order,
        ),
    ],
  );
}

class _MorphingSearchHeader extends StatelessWidget {
  final double maxWidth;
  final AnimationController animation;
  final bool searching;
  final Widget statusButton;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final VoidCallback onOpenSearch;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onCloseSearch;

  const _MorphingSearchHeader({
    required this.maxWidth,
    required this.animation,
    required this.searching,
    required this.statusButton,
    required this.searchController,
    required this.searchFocusNode,
    required this.onOpenSearch,
    required this.onSearchChanged,
    required this.onCloseSearch,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fill = context.raisedSurfaceLevel.colorOf(colorScheme);
    final secondary = colorScheme.onSurfaceVariant;
    final style = AppTextStyle.subheadline.of(context);
    final height = TonalButtonSize.section.button;
    final maxW = math.max(height, maxWidth);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final textDirection = Directionality.of(context);

    return AnimatedBuilder(
      animation: animation,
      child: statusButton,
      builder: (context, statusChild) {
        final raw = animation.value;
        final t = raw.clamp(0.0, 1.0);
        final statusOpacity = (1 - t / 0.48).clamp(0.0, 1.0);
        final statusEase = Curves.easeOut.transform(statusOpacity);
        final statusShift = -14.0 * (1 - statusEase);
        final statusScale = lerpDouble(0.92, 1.0, statusEase)!;

        final isRestingClosed =
            !searching && !animation.isAnimating && raw <= 0.002;
        final overOpen = math.max(0.0, raw - 1.0);
        final overClose = math.max(0.0, -raw);
        final capsuleWidth =
            (height + (maxW - height) * t - math.min(overClose * 28.0, 2.5))
                .clamp(height - 2.5, maxW);
        final capsuleHeight =
            (height -
                    math.min(overOpen * 22.0, 1.5) +
                    math.min(overClose * 28.0, 2.0))
                .clamp(height - 1.5, height + 2.0);
        final contentOpacity = searching
            ? ((t - 0.28) / 0.56).clamp(0.0, 1.0)
            : ((t - 0.52) / 0.48).clamp(0.0, 1.0);
        final iconInset = lerpDouble(8.0, 12.0, t)!;
        final iconSize = lerpDouble(TonalButtonSize.section.icon, 18.0, t)!;
        final iconColor = Color.lerp(colorScheme.onSurface, secondary, t)!;

        return Stack(
          clipBehavior: Clip.none,
          alignment: AlignmentDirectional.centerStart,
          children: [
            if (statusOpacity > 0.005)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: math.max(0.0, maxW - height - 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IgnorePointer(
                    ignoring: searching,
                    child: ExcludeSemantics(
                      excluding: searching,
                      child: Opacity(
                        opacity: statusOpacity,
                        child: Transform.translate(
                          offset: Offset(rtl ? -statusShift : statusShift, 0),
                          child: Transform.scale(
                            scale: statusScale,
                            alignment: AlignmentDirectional.centerStart,
                            child: statusChild,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              end: 0,
              top: (height - (isRestingClosed ? height : capsuleHeight)) / 2,
              width: isRestingClosed ? height : capsuleWidth,
              height: isRestingClosed ? height : capsuleHeight,
              child: isRestingClosed
                  ? TonalButtonTheme(
                      size: TonalButtonSize.section,
                      child: AppBarActionButton(
                        data: IconButtonData(
                          glyph: AppGlyphs.search,
                          tooltip: context.appLocalizations.search,
                          isSelected: searchController.text.isNotEmpty,
                          onPressed: onOpenSearch,
                        ),
                      ),
                    )
                  : DecoratedBox(
                      decoration: ShapeDecoration(
                        color: fill,
                        shape: AppShape.full,
                      ),
                      child: ClipPath(
                        clipper: ShapeBorderClipper(
                          shape: AppShape.full,
                          textDirection: textDirection,
                        ),
                        child: Stack(
                          alignment: AlignmentDirectional.centerStart,
                          children: [
                            PositionedDirectional(
                              start: iconInset,
                              child: GlyphIcon(
                                AppGlyphs.search,
                                size: iconSize,
                                color: iconColor,
                              ),
                            ),
                            if (searching || contentOpacity > 0.01)
                              Positioned.fill(
                                child: IgnorePointer(
                                  ignoring: !searching,
                                  child: Opacity(
                                    opacity: contentOpacity,
                                    child: OverflowBox(
                                      minWidth: maxW,
                                      maxWidth: maxW,
                                      minHeight: height,
                                      maxHeight: height,
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: Row(
                                        children: [
                                          const SizedBox(width: 38),
                                          Expanded(
                                            child: TextField(
                                              controller: searchController,
                                              focusNode: searchFocusNode,
                                              maxLines: 1,
                                              textInputAction:
                                                  TextInputAction.search,
                                              style: style.copyWith(
                                                color: colorScheme.onSurface,
                                              ),
                                              inputFormatters: [
                                                LengthLimitingTextInputFormatter(
                                                  _searchMaxLength,
                                                ),
                                              ],
                                              onChanged: onSearchChanged,
                                              decoration:
                                                  InputDecoration.collapsed(
                                                    hintText: context
                                                        .appLocalizations
                                                        .search,
                                                  ),
                                            ),
                                          ),
                                          Transform.scale(
                                            scale: lerpDouble(
                                              0.68,
                                              1.0,
                                              contentOpacity,
                                            )!,
                                            child: Semantics(
                                              button: true,
                                              label: context
                                                  .appLocalizations
                                                  .close,
                                              excludeSemantics: true,
                                              child: PressSurface(
                                                fill: const Color(0x00000000),
                                                shape: AppShape.full,
                                                onPressed: onCloseSearch,
                                                child: SizedBox(
                                                  width: height,
                                                  height: height,
                                                  child: Center(
                                                    child: GlyphIcon(
                                                      AppGlyphs.close,
                                                      size: 16,
                                                      color: secondary,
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
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterBubbleButton<T extends Object, S extends Enum>
    extends StatelessWidget {
  final ConditionFilterController<T, S> controller;

  const _FilterBubbleButton({required this.controller});

  @override
  Widget build(BuildContext context) {
    return PopupAnchor(
      placement: PopupPlacement.overAnchorEnd,
      targetBuilder: (open) => TonalButtonTheme(
        size: TonalButtonSize.section,
        child: AppBarActionButton(
          data: IconButtonData(
            glyph: AppGlyphs.filter,
            tooltip: context.appLocalizations.filter,
            isSelected: controller.narrowsPastStatus,
            onPressed: open,
          ),
        ),
      ),
      popupBuilder: (bubbleContext) => FilterBubbleShell(
        child: FilterChipBubble<T, S>(
          controller: controller,
          onDone: () => Navigator.of(bubbleContext).pop(),
        ),
      ),
    );
  }
}

/// The status shown, with its count, opening a menu of the others.
class _StatusMenuButton<T extends Object, S extends Enum>
    extends StatelessWidget {
  final ConditionFilterController<T, S> controller;

  const _StatusMenuButton({required this.controller});

  String _countOf(S status) => _grouped.format(controller.countOf(status));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller.counted,
      builder: (context, _) => _PickerButton(
        label: controller.labelOf(controller.status),
        detail: _countOf(controller.status),
        menu: Listenable.merge([controller, controller.counted]),
        items: () => [
          for (final status in controller.statuses)
            PopupMenuItem(
              label: controller.labelOf(status),
              detail: _countOf(status),
              checked: status == controller.status,
              onPressed: () => controller.status = status,
            ),
        ],
      ),
    );
  }
}

/// A pill naming the choice, opening a menu of the choices.
class _PickerButton extends StatelessWidget {
  final String label;
  final String? detail;
  final String? semanticsLabel;

  /// What the menu's items follow while it is open.
  final Listenable menu;
  final List<PopupMenuItem> Function() items;

  const _PickerButton({
    required this.label,
    this.detail,
    this.semanticsLabel,
    required this.menu,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final secondary = context.colorScheme.onSurfaceVariant;
    final detail = this.detail;
    return PopupAnchor(
      placement: PopupPlacement.overAnchorStart,
      targetBuilder: (open) => SizedBox(
        height: TonalButtonSize.section.button,
        child: Semantics(
          label: semanticsLabel,
          child: Card(
            shape: AppShape.full,
            padding: const EdgeInsetsDirectional.only(
              start: 14,
              end: 10,
            ).resolve(Directionality.of(context)),
            onPressed: open,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: context.colorScheme.onSurface),
                  ),
                ),
                if (detail != null)
                  RollingFigure(
                    label: detail,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .toTabular
                        .copyWith(color: secondary),
                    cadence: RollingFigureCadence.live,
                  ),
                GlyphIcon(AppGlyphs.picker, size: 16, color: secondary),
              ],
            ),
          ),
        ),
      ),
      popupBuilder: (_) => ListenableBuilder(
        listenable: menu,
        builder: (_, _) => PopupMenu(items: items()),
      ),
    );
  }
}

class _StatusTabs<T extends Object, S extends Enum> extends StatelessWidget {
  static const _tabWidth = 104.0;

  final ConditionFilterController<T, S> controller;

  const _StatusTabs({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: controller.statuses.length * _tabWidth,
      ),
      child: ListenableBuilder(
        listenable: controller.counted,
        builder: (context, _) => SegmentedControl<S>(
          segments: [
            for (final status in controller.statuses)
              (
                status,
                '${controller.labelOf(status)} '
                    '${_grouped.format(controller.countOf(status))}',
              ),
          ],
          value: controller.status,
          onChanged: (status) => controller.status = status,
        ),
      ),
    );
  }
}
