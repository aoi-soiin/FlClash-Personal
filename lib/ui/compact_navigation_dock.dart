import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/physics.dart'
    show SpringDescription, SpringSimulation, Tolerance;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/hct/hct.dart';
import 'package:prism_ui/icons/icons.dart' show GlyphIcon;
import 'package:prism_ui/prism_ui.dart';

final _collapseSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 480),
  bounce: 0.25,
);
final _expandSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 500),
  bounce: 0.26,
);
const _springTolerance = Tolerance(distance: 0.008, velocity: 0.06);

const _edge = 21.0;
const _barPadding = 4.0;
const _iconSize = 28.0;
const _labelGap = 1.0;
const _labelInset = 2.0;
const _labelSize = 10.0;
const _labelLeading = 12.0;
const _contentLift = 1.0;
const _minLabelSize = 9.0;
const _minCell = 54.0;
const _titleRoom = 12.0;
const _crowdedOverlap = 8.25;
const _minFourLens = 94.0;

typedef _Spread = ({
  double rest,
  double reach,
  double most,
  double loose,
  double slack,
});

const _fiveSpread = (
  rest: 8.25,
  reach: 34.0,
  most: 20.0,
  loose: 22.0,
  slack: 78.0,
);

_Spread _fourSpread({required bool shortTitles}) => (
  rest: shortTitles ? 40 / 3 : 28 / 3,
  reach: 40.0,
  most: 22.0,
  loose: 28.0,
  slack: 82.0,
);

class _RestDockLayout {
  _RestDockLayout({
    required this.inset,
    required this.cells,
    required this.lenses,
  }) : centers = _centersOf(inset, cells);

  factory _RestDockLayout.even(double span, int count, double lens) {
    if (count <= 1) {
      return _RestDockLayout(
        inset: _barPadding,
        cells: [if (count == 1) math.max(span - _barPadding * 2, 0)],
        lenses: [if (count == 1) span],
      );
    }
    final overlap = (lens * count - span) / (count - 1);
    return _RestDockLayout(
      inset: overlap / 2,
      cells: List.filled(count, math.max(lens - overlap, 0)),
      lenses: List.filled(count, lens),
    );
  }

  factory _RestDockLayout.titled(
    double span,
    List<double> rooms,
    double overlap,
  ) {
    final room = math.max(span - overlap, 0.0);
    final total = rooms.fold(0.0, (sum, value) => sum + value);
    final cells = total <= room
        ? [for (final want in rooms) want * room / total]
        : _squeezeRooms(rooms, room);
    return _RestDockLayout(
      inset: overlap / 2,
      cells: cells,
      lenses: [for (final cell in cells) cell + overlap],
    );
  }

  final double inset;
  final List<double> cells;
  final List<double> lenses;
  final List<double> centers;

  static List<double> _centersOf(double inset, List<double> cells) {
    final centers = <double>[];
    var x = inset;
    for (final cell in cells) {
      centers.add(x + cell / 2);
      x += cell;
    }
    return centers;
  }

  static List<double> _squeezeRooms(List<double> rooms, double room) {
    var count = rooms.length;
    final left = [for (final want in rooms) want];
    var cut = (left.fold(0.0, (sum, want) => sum + want) - room) / count;
    while (count > 0) {
      var trimmed = false;
      for (var i = 0; i < left.length; i++) {
        if (left[i] > 0 && left[i] < cut) {
          room -= left[i];
          left[i] = 0;
          count--;
          trimmed = true;
        }
      }
      if (!trimmed) {
        break;
      }
      cut = count == 0
          ? 0
          : (left.fold(0.0, (sum, want) => sum + want) - room) / count;
    }
    return [for (final want in left) math.max(0.0, want - cut)];
  }
}

/// Mirrors Prism's `_dockLayout` so the morphing surface lands pixel-identical
/// to `NavigationDock` across 2-5 destinations and all locales.
_RestDockLayout _computeDockLayout(double span, List<double> titles) {
  final count = titles.length;
  if (count <= 3) {
    return _RestDockLayout.even(
      span,
      count,
      (span + _barPadding * 2 * (count - 1)) / math.max(count, 1),
    );
  }
  final widest = titles.reduce(math.max);
  final rooms = [
    for (final title in titles) math.max(_minCell, title + _titleRoom),
  ];
  final shortTitles = widest + _titleRoom <= _minCell;
  final spread = count == 4
      ? _fourSpread(shortTitles: shortTitles)
      : _fiveSpread;
  final wanted = rooms.reduce((sum, room) => sum + room);
  if (span < wanted + spread.slack) {
    return _RestDockLayout.titled(span, rooms, _crowdedOverlap);
  }
  final lens = math.max(
    (span + spread.rest * (count - 1)) / count,
    widest + spread.reach,
  );
  if ((lens * count - span) / (count - 1) > spread.most) {
    return _RestDockLayout.titled(span, rooms, spread.loose);
  }
  return _RestDockLayout.even(
    span,
    count,
    count == 4 && shortTitles ? math.max(lens, _minFourLens) : lens,
  );
}

({double width, double height}) _measureDockLabel(
  BuildContext context,
  String label,
  TextStyle style,
) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
    maxLines: 1,
  )..layout();
  final size = (width: painter.width, height: painter.height);
  painter.dispose();
  return size;
}

class CompactNavigationDock extends StatefulWidget {
  const CompactNavigationDock({
    super.key,
    required this.controller,
    required this.onRight,
    required this.destinations,
    required this.selectedIndex,
    required this.expandLabel,
    required this.onSelected,
  });

  static const _diameter = 48.0;

  final ScrollChromeController controller;
  final bool onRight;
  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final String expandLabel;
  final ValueChanged<int> onSelected;

  @override
  State<CompactNavigationDock> createState() => _CompactNavigationDockState();
}

class _CompactNavigationDockState extends State<CompactNavigationDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController.unbounded(
    vsync: this,
    value: widget.controller.value ? 0.0 : 1.0,
  );
  bool _expanded = true;

  ({
    List<String> labels,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
    Locale? locale,
  })?
  _measuredFor;
  List<({double width, double height})> _labelSizes = const [];

  @override
  void initState() {
    super.initState();
    _expanded = widget.controller.value;
    widget.controller.addListener(_handleChromeChanged);
  }

  @override
  void didUpdateWidget(covariant CompactNavigationDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleChromeChanged);
      widget.controller.addListener(_handleChromeChanged);
      _expanded = widget.controller.value;
      _animateTo(_expanded, immediate: true);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleChromeChanged);
    _progress.dispose();
    super.dispose();
  }

  void _handleChromeChanged() {
    final next = widget.controller.value;
    if (next == _expanded) {
      return;
    }
    _expanded = next;
    _animateTo(next);
  }

  void _animateTo(bool expanded, {bool immediate = false}) {
    final target = expanded ? 0.0 : 1.0;
    if (immediate || !mounted || MediaQuery.disableAnimationsOf(context)) {
      _progress.value = target;
      return;
    }
    _progress.animateWith(
      SpringSimulation(
        expanded ? _expandSpring : _collapseSpring,
        _progress.value,
        target,
        _progress.velocity,
        tolerance: _springTolerance,
      ),
    );
  }

  List<({double width, double height})> _measureLabels(TextStyle style) {
    final key = (
      labels: [
        for (final destination in widget.destinations) destination.label,
      ],
      style: style,
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    final last = _measuredFor;
    if (last == null ||
        !listEquals(last.labels, key.labels) ||
        last.style != key.style ||
        last.scaler != key.scaler ||
        last.direction != key.direction ||
        last.locale != key.locale) {
      _measuredFor = key;
      _labelSizes = [
        for (final label in key.labels)
          _measureDockLabel(context, label, style),
      ];
    }
    return _labelSizes;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.destinations.isEmpty) {
      return const SizedBox.shrink();
    }
    final bottom = math.max(_edge, MediaQuery.paddingOf(context).bottom);
    final height = NavigationDock.heightOf(context);
    final safeIndex = widget.selectedIndex.clamp(
      0,
      widget.destinations.length - 1,
    );
    final selected = widget.destinations[safeIndex];
    final colors = context.colorScheme;
    final glass = LiquidGlassScope.of(context);
    final style = LiquidGlassStyle.pill(colors);
    final baseLabelStyle = AppTextStyle.custom(
      context,
      size: _labelSize,
      leading: _labelLeading,
      weight: FontWeight.w500,
    );
    final measuredLabels = _measureLabels(baseLabelStyle);
    final lineHeight = measuredLabels.fold(
      0.0,
      (maxHeight, label) => math.max(maxHeight, label.height),
    );
    final dock = NavigationDock(
      destinations: widget.destinations,
      selectedIndex: safeIndex,
      onSelected: widget.onSelected,
    );

    return SizedBox(
      width: double.infinity,
      height: 8 + height + bottom,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = math.max(0.0, constraints.maxWidth - 2 * _edge);
          final dockCap = widget.destinations.length >= 5
              ? 398.0
              : widget.destinations.length * 86.0 + 16;
          final fullWidth = math.min(available, dockCap);
          final diameter = math.min(CompactNavigationDock._diameter, fullWidth);
          final fullMargin = (constraints.maxWidth - fullWidth) / 2;
          final restLayout = _computeDockLayout(
            math.max(0.0, fullWidth - _barPadding * 2),
            [for (final label in measuredLabels) label.width],
          );
          var labelScale = 1.0;
          for (var i = 0; i < measuredLabels.length; i++) {
            final room = restLayout.cells[i] - _labelInset * 2;
            if (room > 0 && measuredLabels[i].width > room) {
              labelScale = math.min(labelScale, room / measuredLabels[i].width);
            }
          }
          labelScale = math.max(labelScale, _minLabelSize / _labelSize);
          final labelStyle = labelScale == 1.0
              ? baseLabelStyle
              : AppTextStyle.custom(
                  context,
                  size: _labelSize * labelScale,
                  leading: _labelLeading,
                  weight: FontWeight.w500,
                );

          return AnimatedBuilder(
            animation: _progress,
            child: dock,
            builder: (context, dockChild) {
              final raw = _progress.value;
              final settledExpanded =
                  _expanded && !_progress.isAnimating && raw <= 0.004;
              final settledCollapsed =
                  !_expanded && !_progress.isAnimating && raw >= 0.996;
              final t = settledExpanded
                  ? 0.0
                  : settledCollapsed
                  ? 1.0
                  : raw.clamp(0.0, 1.0);
              final morphing = !settledExpanded;
              final maxOuterWidth = math.max(
                fullWidth,
                constraints.maxWidth - 20.0,
              );
              final overExpand = settledExpanded || settledCollapsed
                  ? 0.0
                  : math.max(0.0, -raw);
              final overCollapse = settledExpanded || settledCollapsed
                  ? 0.0
                  : math.max(0.0, raw - 1.0);
              final extraExpandW = math.min(
                overExpand * 220.0,
                maxOuterWidth - fullWidth,
              );
              final shrinkCollapseW = math.min(overCollapse * 115.0, 6.0);
              final width =
                  (lerpDouble(fullWidth, diameter, t)! +
                          extraExpandW -
                          shrinkCollapseW)
                      .clamp(diameter - 6.0, maxOuterWidth);
              final extraExpandH = math.min(overExpand * 48.0, 3.0);
              final extraCollapseH = math.min(overCollapse * 95.0, 5.0);
              final paneHeight =
                  (lerpDouble(height, diameter, t)! -
                          extraExpandH +
                          extraCollapseH)
                      .clamp(diameter - 4.0, height + 5.0);
              final maxMargin = math.max(fullMargin, _edge + 3.0);
              final margin =
                  (lerpDouble(fullMargin, _edge, t)! -
                          extraExpandW / 2 +
                          shrinkCollapseW / 2)
                      .clamp(10.0, maxMargin);
              final bottomOffset = bottom + (height - paneHeight) / 2;
              final canExpand = !_expanded && t > 0.85;
              final capsuleLeft = widget.onRight
                  ? constraints.maxWidth - margin - width
                  : margin;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Keep NavigationDock laid out while morphing so handing
                  // back at rest skips a cold layout and measurement frame.
                  Positioned.fill(
                    child: Visibility(
                      visible: !morphing,
                      maintainState: true,
                      maintainAnimation: true,
                      maintainSize: true,
                      child: TickerMode(
                        enabled: !morphing,
                        child: IgnorePointer(
                          ignoring: morphing,
                          child: ExcludeSemantics(
                            excluding: morphing,
                            child: dockChild!,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (morphing)
                    Positioned(
                      left: widget.onRight ? null : margin,
                      right: widget.onRight ? margin : null,
                      bottom: bottomOffset,
                      width: width,
                      height: paneHeight,
                      child: _MorphSurface(
                        colors: colors,
                        glass: glass,
                        style: style,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            _MorphDestinations(
                              destinations: widget.destinations,
                              selectedIndex: safeIndex,
                              expanding: _expanded,
                              onRight: widget.onRight,
                              progress: t,
                              restLayout: restLayout,
                              screenWidth: constraints.maxWidth,
                              diameter: diameter,
                              fullWidth: fullWidth,
                              fullLeft: fullMargin,
                              capsuleLeft: capsuleLeft,
                              capsuleWidth: width,
                              capsuleHeight: paneHeight,
                              dockHeight: height,
                              labelStyle: labelStyle,
                              lineHeight: lineHeight,
                              colors: colors,
                              glass: glass,
                            ),
                            if (canExpand)
                              Tooltip(
                                message: widget.expandLabel,
                                child: Semantics(
                                  label:
                                      '${selected.label}, ${widget.expandLabel}',
                                  button: true,
                                  onTap: widget.controller.show,
                                  child: ExcludeSemantics(
                                    child: PressSurface(
                                      fill: Colors.transparent,
                                      shape: AppShape.circle,
                                      onPressed: widget.controller.show,
                                      child: SizedBox.square(
                                        dimension: diameter,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _MorphDestinations extends StatelessWidget {
  const _MorphDestinations({
    required this.destinations,
    required this.selectedIndex,
    required this.expanding,
    required this.onRight,
    required this.progress,
    required this.restLayout,
    required this.screenWidth,
    required this.diameter,
    required this.fullWidth,
    required this.fullLeft,
    required this.capsuleLeft,
    required this.capsuleWidth,
    required this.capsuleHeight,
    required this.dockHeight,
    required this.labelStyle,
    required this.lineHeight,
    required this.colors,
    required this.glass,
  });

  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final bool expanding;
  final bool onRight;
  final double progress;
  final _RestDockLayout restLayout;
  final double screenWidth;
  final double diameter;
  final double fullWidth;
  final double fullLeft;
  final double capsuleLeft;
  final double capsuleWidth;
  final double capsuleHeight;
  final double dockHeight;
  final TextStyle labelStyle;
  final double lineHeight;
  final ColorScheme colors;
  final bool glass;

  Color _platterColor() {
    if (!glass) {
      return SurfaceLevel.floatingOf(colors).next.colorOf(colors);
    }
    final tone = colors.brightness == Brightness.dark ? 4.0 : 90.0;
    final secondary = Hct.fromInt(colors.secondary.toARGB32());
    final hct = Hct.from(secondary.hue, secondary.chroma, tone);
    return Color(hct.toInt()).withValues(alpha: 0.85);
  }

  /// Maps a resting bar X into the live capsule; past [fullWidth] it scales
  /// proportionally so icons follow the elastic overshoot smoothly to rest.
  double _liveSlotX(int index) {
    final restX = _barPadding + restLayout.centers[index];
    if (capsuleWidth > fullWidth && fullWidth > 0) {
      return restX * (capsuleWidth / fullWidth);
    }
    return fullLeft + restX - capsuleLeft;
  }

  @override
  Widget build(BuildContext context) {
    final othersOpacity = expanding
        ? (1 - (progress - 0.04) / 0.68).clamp(0.0, 1.0)
        : (1 - progress / 0.40).clamp(0.0, 1.0);
    final labelOpacity = expanding
        ? (1 - (progress - 0.04) / 0.56).clamp(0.0, 1.0)
        : (1 - progress / 0.32).clamp(0.0, 1.0);
    final platterOpacity = (1 - progress / 0.65).clamp(0.0, 1.0);
    final selected = destinations[selectedIndex];
    final restScreenX =
        fullLeft + _barPadding + restLayout.centers[selectedIndex];
    final collapsedScreenX = onRight
        ? (screenWidth - _edge - diameter / 2)
        : (_edge + diameter / 2);
    final double rawSelectedX;
    if (capsuleWidth > fullWidth && fullWidth > 0) {
      rawSelectedX =
          (_barPadding + restLayout.centers[selectedIndex]) *
          (capsuleWidth / fullWidth);
    } else {
      rawSelectedX =
          lerpDouble(restScreenX, collapsedScreenX, progress)! - capsuleLeft;
    }
    final edgeInset = math.min(capsuleWidth / 2, capsuleHeight / 2);
    final selectedX = rawSelectedX.clamp(
      edgeInset,
      math.max(edgeInset, capsuleWidth - edgeInset),
    );
    final selectedIconSize = lerpDouble(_iconSize, 23.0, progress)!;
    final restInnerHeight = math.max(0.0, dockHeight - _barPadding * 2);
    final restColumnHeight = _iconSize + _labelGap + lineHeight;
    final restIconTop =
        _barPadding + (restInnerHeight - _contentLift - restColumnHeight) / 2;
    final collapsedIconTop = (capsuleHeight - selectedIconSize) / 2;
    final selectedIconTop = lerpDouble(
      restIconTop + (capsuleHeight - dockHeight) / 2,
      collapsedIconTop,
      progress,
    )!;

    final restLensWidth =
        restLayout.lenses[selectedIndex] *
        (capsuleWidth > fullWidth ? capsuleWidth / fullWidth : 1.0);
    final platterHeight = math.max(0.0, capsuleHeight - _barPadding * 2);
    final platterWidth = lerpDouble(restLensWidth, platterHeight, progress)!;
    final platterColor = _platterColor();
    final selectedBoxWidth = math.max(restLayout.cells[selectedIndex], 64.0);

    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (platterOpacity > 0.005)
              Positioned(
                left: selectedX - platterWidth / 2,
                top: (capsuleHeight - platterHeight) / 2,
                width: platterWidth,
                height: platterHeight,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: platterColor.withValues(
                      alpha: platterColor.a * platterOpacity,
                    ),
                    shape: AppShape.full,
                  ),
                ),
              ),
            if (othersOpacity > 0.005)
              for (var i = 0; i < destinations.length; i++)
                if (i != selectedIndex)
                  _buildOtherItem(
                    destinations[i],
                    index: i,
                    opacity: othersOpacity,
                  ),
            Positioned(
              left: selectedX - selectedBoxWidth / 2,
              top: selectedIconTop,
              width: selectedBoxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlyphIcon(
                    selected.glyph,
                    size: selectedIconSize,
                    fill: 1,
                    color: colors.primary,
                  ),
                  if (labelOpacity > 0.005)
                    Opacity(
                      opacity: labelOpacity,
                      child: Padding(
                        padding: const EdgeInsets.only(top: _labelGap),
                        child: SizedBox(
                          height: lineHeight,
                          child: Center(
                            child: Text(
                              selected.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: labelStyle.copyWith(color: colors.primary),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtherItem(
    NavigationDockDestination destination, {
    required int index,
    required double opacity,
  }) {
    final slotX = _liveSlotX(index);
    final scale = lerpDouble(0.90, 1.0, opacity)!;
    final color = colors.onSurfaceVariant;
    final cellWidth = restLayout.cells[index];
    final itemWidth = math.max(cellWidth, 64.0);
    final itemHeight = math.max(0.0, capsuleHeight - _barPadding * 2);
    return Positioned(
      left: slotX - itemWidth / 2,
      top: _barPadding,
      height: itemHeight,
      width: itemWidth,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              _labelInset,
              0,
              _labelInset,
              _contentLift,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GlyphIcon(
                  destination.glyph,
                  size: _iconSize,
                  fill: 1,
                  color: color,
                ),
                const SizedBox(height: _labelGap),
                SizedBox(
                  height: lineHeight,
                  child: Center(
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle.copyWith(color: color),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MorphSurface extends StatelessWidget {
  const _MorphSurface({
    required this.colors,
    required this.glass,
    required this.style,
    required this.child,
  });

  final ColorScheme colors;
  final bool glass;
  final LiquidGlassStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    final contents = ClipPath(
      key: const ValueKey('capsule-morph-surface'),
      clipper: ShapeBorderClipper(
        shape: AppShape.full,
        textDirection: textDirection,
      ),
      child: child,
    );
    return glass
        ? LiquidGlass(style: style, child: contents)
        : DecoratedBox(
            decoration: ShapeDecoration(
              color: SurfaceLevel.floatingOf(colors).colorOf(colors),
              shape: AppShape.full,
              shadows: dockShadows(colors),
            ),
            child: contents,
          );
  }
}
