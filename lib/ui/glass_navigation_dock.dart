import 'dart:math' as math;

import 'package:fl_clash/ui/glass_navigation_dock_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' show GlyphIcon;
import 'package:prism_ui/lens_content.dart';
import 'package:prism_ui/prism_ui.dart';

const _shadowRoom = 8.0;
const _hitSlop = 8.0;
const _maxItemExtent = 86.0;
const _fullWidthCount = 5;
const _widestPhone = 440.0;
const _liftSnap = 0.975;
const _liftRelease = 0.04;
const _jellySpeed = 3.0;
const _jellyStretch = 0.2;
const _jellyBrake = 25.0;
const _jellySquash = 0.15;
const _jellyRest = 3e-3;
const _glowReach = 28.0;
const _glowGrowth = 3.0;
const _glowPeak = 0.06;
const _glowWash = 0.7;
const _overdrag = 0.35;
const _pullLimit = 7 / 32;
const _flingProjection = Duration(milliseconds: 100);

final _trackSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 120),
);
final _pressSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 311,
  ratio: 0.593,
);
final _followSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 1024,
  ratio: 0.9,
);
final _liftSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 250),
);
final _travelSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 400),
  bounce: 0.15,
);
final _jellySpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 100,
  ratio: 0.4,
);
final _glowInSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 100),
);
final _glowOutSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 500),
);

double _rubberBand(double overshoot, double limit) {
  final pull = 1 - 1 / (overshoot.abs() * 0.55 / limit + 1);
  return limit * pull * overshoot.sign;
}

double _saturate(double value) => 1 - 2 / (math.exp(2 * value) + 1);

class GlassNavigationDock extends StatelessWidget {
  const GlassNavigationDock({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static double _bottomMarginOf(BuildContext context) =>
      math.max(dockEdgeMargin, MediaQuery.paddingOf(context).bottom);

  @override
  Widget build(BuildContext context) {
    final height = NavigationDock.heightOf(context);
    final bottomMargin = _bottomMarginOf(context);
    final dock = Stack(
      children: [
        // Absorb pointer events in the bottom margin below the floating pill
        // so list items peeking underneath cannot be accidentally tapped.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: bottomMargin,
          child: const ExcludeSemantics(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              child: SizedBox.expand(),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            dockEdgeMargin,
            _shadowRoom,
            dockEdgeMargin,
            bottomMargin,
          ),
          child: _DockHitSlop(
            child: SizedBox(
              height: height,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: _DockHitSlop(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: destinations.length >= _fullWidthCount
                              ? _widestPhone - dockEdgeMargin * 2
                              : destinations.length * _maxItemExtent +
                                    dockBarPadding * 4,
                        ),
                        child: GlassNavigationBar(
                          destinations: destinations,
                          selectedIndex: selectedIndex,
                          onSelected: onSelected,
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
    return SizedBox(
      width: double.infinity,
      height: _shadowRoom + height + bottomMargin,
      child: RepaintBoundary(child: LayoutBuilder(builder: (_, _) => dock)),
    );
  }
}

class _DockHitSlop extends SingleChildRenderObjectWidget {
  const _DockHitSlop({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderDockHitSlop();
}

class _RenderDockHitSlop extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.contains(position)) {
      return super.hitTest(result, position: position);
    }
    if (size.isEmpty ||
        !(Offset.zero & size).inflate(_hitSlop).contains(position)) {
      return false;
    }
    if (!hitTestChildren(result, position: _onSpine(position))) {
      return false;
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  // A pill's rounded ends clip hit tests; its straight core never does.
  Offset _onSpine(Offset position) {
    final radius = size.shortestSide / 2;
    return Offset(
      clampDouble(position.dx, radius, size.width - radius),
      size.height / 2,
    );
  }
}

class GlassNavigationBar extends StatefulWidget {
  const GlassNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<GlassNavigationBar> createState() => _GlassNavigationBarState();
}

class _GlassNavigationBarState extends State<GlassNavigationBar>
    with TickerProviderStateMixin {
  late final DockSpring _lens = DockSpring(this, _selectedIndex.toDouble());
  late final DockSpring _lift = DockSpring(this, 0);
  late final DockSpring _swell = DockSpring(this, 0);
  late final DockSpring _stretch = DockSpring(this, 0);
  late final DockSpring _jelly = DockSpring(this, 0, rest: _jellyRest);
  late final DockSpring _glow = DockSpring(this, 0);
  late final DockSpring _glowSpread = DockSpring(this, 0);
  final ValueNotifier<LiquidGlassGlow> _touchGlow = ValueNotifier(
    LiquidGlassGlow.none,
  );
  Offset _glowAt = Offset.zero;
  late final Listenable _barMotion = Listenable.merge([_swell, _stretch]);
  late final Listenable _motion = Listenable.merge([_lens, _lift, _jelly]);
  bool _lifted = false;
  int? _pointer;
  int? _pressedIndex;
  double _pressX = 0;
  bool _dragging = false;
  bool _dropping = false;
  VelocityTracker? _tracker;

  int get _lastIndex => math.max(0, widget.destinations.length - 1);

  int get _selectedIndex => widget.selectedIndex.clamp(0, _lastIndex);

  DockLayout _layout = DockLayout.even(0, 0, 0);
  ({
    List<String> labels,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
    Locale? locale,
  })?
  _measuredFor;
  List<({double width, double height})> _labelSizes = const [];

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
        for (final label in key.labels) measureDockLabel(context, label, style),
      ];
    }
    return _labelSizes;
  }

  @override
  void initState() {
    super.initState();
    _lens
      ..addListener(_wobble)
      ..addListener(_dropLift);
    _lift
      ..addListener(_dropLift)
      ..addListener(_noteLift);
    _glow.addListener(_shine);
    _glowSpread.addListener(_shine);
    PaintingBinding.instance.systemFonts.addListener(_remeasureLabels);
  }

  void _remeasureLabels() => setState(() => _measuredFor = null);

  @override
  void didUpdateWidget(covariant GlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pressedIndex case final index?) {
      final before = oldWidget.destinations[index];
      final after = widget.destinations.elementAtOrNull(index);
      if (before.glyph != after?.glyph || before.label != after?.label) {
        _endPress();
      }
    }
    final rest = _selectedIndex.toDouble();
    if (_pressedIndex == null && _lens.target != rest) {
      _lens.springTo(rest, _travelSpring);
    }
  }

  @override
  void dispose() {
    _lens.dispose();
    _lift.dispose();
    _swell.dispose();
    _stretch.dispose();
    _jelly.dispose();
    _glow.dispose();
    _glowSpread.dispose();
    _touchGlow.dispose();
    PaintingBinding.instance.systemFonts.removeListener(_remeasureLabels);
    super.dispose();
  }

  void _wobble() {
    final velocity = _lens.velocity;
    final braking = math.max(0.0, -_lens.acceleration * velocity.sign);
    final target =
        _jellyStretch * _saturate(velocity.abs() / _jellySpeed) -
        _jellySquash * _saturate(braking / _jellyBrake);
    if (target != _jelly.target) {
      _jelly.springTo(target, _jellySpring);
    }
  }

  void _shine() {
    final glow = _glow.value;
    _touchGlow.value = LiquidGlassGlow(
      center: _glowAt,
      reach: _glowReach * (1 + _glowGrowth * _glowSpread.value),
      strength: _glowPeak * glow * glow,
      wash: _glowWash,
    );
  }

  void _noteLift() {
    final lifted = _lift.value > 0;
    if (lifted != _lifted) {
      setState(() => _lifted = lifted);
    }
  }

  void _dropLift() {
    if (!_dropping || _pointer != null || _lift.value < _liftSnap) return;
    if ((_lens.target - _lens.value).abs() > _liftRelease) return;
    _dropping = false;
    _lift.springTo(0, _liftSpring);
  }

  double _positionAt(Offset localPosition) {
    final width = context.size!.width;
    final dx = Directionality.of(context) == TextDirection.ltr
        ? localPosition.dx
        : width - localPosition.dx;
    final position = _layout.positionOf(dx - dockBarPadding);
    if (position < 0) return _rubberBand(position, _overdrag);
    if (position > _lastIndex) {
      return _lastIndex + _rubberBand(position - _lastIndex, _overdrag);
    }
    return position;
  }

  int _indexAt(double position) =>
      _layout.indexAt(_layout.centerAt(position)).clamp(0, _lastIndex);

  void _handlePointerDown(PointerDownEvent event) {
    if (_pointer != null || event.buttons & kPrimaryButton == 0) return;
    _pointer = event.pointer;
    _tracker = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.localPosition);
    _swell.springTo(1, _pressSpring);
    _glowAt = event.localPosition;
    _glowSpread.jumpTo(0);
    _glow.springTo(1, _glowInSpring);
    if (widget.destinations.isEmpty) return;
    final index = _indexAt(_positionAt(event.localPosition));
    _pressedIndex = index;
    _pressX = event.localPosition.dx;
    _dragging = false;
    _dropping = false;
    _lift.springTo(1, _liftSpring);
    _lens.springTo(index.toDouble(), _travelSpring);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _tracker?.addPosition(event.timeStamp, event.localPosition);
    _glowAt = event.localPosition;
    _shine();
    if (_pressedIndex == null) return;
    if (!_dragging) {
      if ((event.localPosition.dx - _pressX).abs() < kTouchSlop) return;
      _dragging = true;
    }
    final size = context.size!;
    final overshoot =
        event.localPosition.dx - event.localPosition.dx.clamp(0.0, size.width);
    _stretch.springTo(
      _rubberBand(overshoot, size.shortestSide * _pullLimit),
      _trackSpring,
    );
    final position = _positionAt(event.localPosition);
    _lens.springTo(position, _followSpring);
    final index = _indexAt(position);
    if (index != _pressedIndex) {
      HapticFeedback.selectionClick();
      _pressedIndex = index;
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _endPress(event);
  }

  void _endPress([PointerEvent? event]) {
    _pointer = null;
    final tracker = _tracker;
    _tracker = null;
    if (event is PointerUpEvent && tracker != null && _dragging) {
      final pressed = _pressedIndex;
      if (pressed != null) {
        final extent = _layout.pitchAt(_lens.target);
        final direction = Directionality.of(context) == TextDirection.ltr
            ? 1
            : -1;
        final lead =
            tracker.getVelocity().pixelsPerSecond.dx /
            extent *
            direction *
            _flingProjection.inMicroseconds /
            Duration.microsecondsPerSecond;
        final index = (_lens.target + lead)
            .round()
            .clamp(pressed - 1, pressed + 1)
            .clamp(0, _lastIndex);
        if (index != pressed) {
          HapticFeedback.selectionClick();
          _pressedIndex = index;
        }
      }
    }
    final index = _pressedIndex;
    if (index != null) {
      final commit = event is PointerUpEvent;
      _pressedIndex = null;
      _dragging = false;
      _dropping = true;
      _lens.springTo(
        (commit ? index : _selectedIndex).toDouble(),
        _travelSpring,
      );
      _dropLift();
      if (commit && index != widget.selectedIndex) {
        widget.onSelected(index);
      }
    }
    _glow.springTo(0, _glowOutSpring);
    _glowSpread.springTo(1, _glowOutSpring);
    _stretch.springTo(0, _pressSpring);
    _swell.springTo(0, _pressSpring);
  }

  Widget _buildContents(
    BuildContext context,
    BoxConstraints constraints,
    List<({double width, double height})> labels,
    double lineHeight,
    bool glass,
  ) {
    final layout = _layout = computeDockLayout(constraints.maxWidth, [
      for (final label in labels) label.width,
    ]);
    var labelScale = 1.0;
    for (final (index, label) in labels.indexed) {
      final room = layout.cells[index] - dockLabelInset * 2;
      if (label.width > room) {
        labelScale = math.min(labelScale, room / label.width);
      }
    }
    labelScale = math.max(labelScale, dockMinLabelSize / dockLabelSize);
    final scaledStyle = AppTextStyle.custom(
      context,
      size: dockLabelSize * labelScale,
      leading: dockLabelLeading,
      weight: FontWeight.w500,
    );
    Rect lensRect() => layout.lensRect(
      position: _lens.value,
      stretch: _jelly.value,
      height: constraints.maxHeight,
      lift: _lift.value,
    );
    Widget items(DockLensPart part) => Padding(
      padding: EdgeInsets.symmetric(horizontal: layout.inset),
      child: Row(
        children: [
          for (final (index, destination) in widget.destinations.indexed)
            SizedBox(
              width: layout.cells[index],
              child: _DockItem(
                destination: destination,
                selected: index == _selectedIndex,
                index: index,
                part: part,
                lens: _lens,
                slots: layout,
                jelly: _jelly,
                lift: _lift,
                labelStyle: scaledStyle,
                labelHeight: lineHeight,
              ),
            ),
        ],
      ),
    );
    final lensed = glass && _lifted && widget.destinations.isNotEmpty;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ..._buildLensLayers(context, lensRect, glass: glass),
        items(lensed ? DockLensPart.outside : DockLensPart.both),
        if (lensed)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _motion,
                  builder: (context, child) => LensContent(
                    rect: lensRect(),
                    textDirection: Directionality.of(context),
                    lift: _lift.value,
                    style: LiquidGlassStyle.lensContent(context.colorScheme),
                    ground: SurfaceLevel.floatingOf(
                      context.colorScheme,
                    ).colorOf(context.colorScheme),
                    child: child!,
                  ),
                  child: items(DockLensPart.inside),
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _buildLensLayers(
    BuildContext context,
    Rect Function() lensRect, {
    required bool glass,
  }) {
    if (widget.destinations.isEmpty) return const [];
    final colorScheme = context.colorScheme;
    final platter = neutralDockPlatterColor(colorScheme);
    final strength = colorScheme.brightness == Brightness.dark ? 3.0 : 1.0;
    return [
      AnimatedBuilder(
        animation: _motion,
        builder: (_, _) {
          final rect = lensRect();
          final lifted = _lift.value.clamp(0.0, 1.0);
          final color = glass
              ? platter.withValues(alpha: platter.a * (1 - lifted))
              : Color.alphaBlend(
                  colorScheme.onSurface.withValues(alpha: 0.06 * lifted),
                  platter,
                );
          return PositionedDirectional(
            start: rect.left,
            top: rect.top,
            width: rect.width,
            height: rect.height,
            child: DecoratedBox(
              decoration: ShapeDecoration(color: color, shape: AppShape.full),
            ),
          );
        },
      ),
      if (glass)
        AnimatedBuilder(
          animation: _motion,
          builder: (_, _) {
            final rect = lensRect();
            return Positioned.directional(
              textDirection: Directionality.of(context),
              start: rect.left,
              top: rect.top,
              width: rect.width,
              height: rect.height,
              child: IgnorePointer(
                child: LensGlass(
                  lift: _lift.value,
                  shadow: BoxShadow(
                    color: colorScheme.shadow.withValues(
                      alpha: 0.055 * strength,
                    ),
                    blurRadius: 5,
                    offset: const Offset(0, 8),
                  ),
                ),
              ),
            );
          },
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final baseStyle = AppTextStyle.custom(
      context,
      size: dockLabelSize,
      leading: dockLabelLeading,
      weight: FontWeight.w500,
    );
    final labels = _measureLabels(baseStyle);
    final lineHeight = labels.fold(
      0.0,
      (height, label) => math.max(height, label.height),
    );
    final glass = LiquidGlassScope.of(context);
    final content = Surface(
      color: glass
          ? Colors.transparent
          : SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme),
      shape: AppShape.full,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        child: Padding(
          padding: const EdgeInsets.all(dockBarPadding),
          child: _DockFilledBoundary(
            child: LayoutBuilder(
              builder: (context, constraints) => _buildContents(
                context,
                constraints,
                labels,
                lineHeight,
                glass,
              ),
            ),
          ),
        ),
      ),
    );
    final bar = glass
        ? ValueListenableBuilder(
            valueListenable: _touchGlow,
            builder: (_, glow, child) => LiquidGlass(
              style: LiquidGlassStyle.pill(colorScheme),
              glow: glow,
              child: child,
            ),
            child: content,
          )
        : DecoratedBox(
            decoration: ShapeDecoration(
              shape: AppShape.full,
              shadows: dockShadows(colorScheme),
            ),
            child: content,
          );
    return AnimatedBuilder(
      animation: _barMotion,
      builder: (_, child) => DockPressTransform(
        lift: _swell.value,
        pull: Offset(_stretch.value, 0),
        child: child,
      ),
      child: bar,
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.destination,
    required this.selected,
    required this.index,
    required this.part,
    required this.lens,
    required this.slots,
    required this.jelly,
    required this.lift,
    required this.labelStyle,
    required this.labelHeight,
  });

  final NavigationDockDestination destination;
  final bool selected;
  final int index;
  final DockLensPart part;
  final DockSpring lens;
  final DockLayout slots;
  final ValueListenable<double> jelly;
  final ValueListenable<double> lift;
  final TextStyle labelStyle;
  final double labelHeight;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final color = colorScheme.onSurfaceVariant;
    final content = DockLensTint(
      part: part,
      lens: lens,
      slots: slots,
      jelly: jelly,
      lift: lift,
      index: index,
      color: LensContent.lit(context, colorScheme.primary),
      textDirection: Directionality.of(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          dockLabelInset,
          0,
          dockLabelInset,
          dockContentLift,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GlyphIcon(
              destination.glyph,
              size: dockIconSize,
              color: color,
              fill: 1,
            ),
            const SizedBox(height: dockLabelGap),
            SizedBox(
              height: labelHeight,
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
    );
    if (part == DockLensPart.inside) return content;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: content,
    );
  }
}

class _DockFilledBoundary extends StatelessWidget {
  const _DockFilledBoundary({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final filled = BarItemPresence.filledOf(context);
    final boundary = RepaintBoundary(child: child);
    if (filled == null) return boundary;
    return ValueListenableBuilder(
      valueListenable: filled,
      builder: (_, filled, child) => Visibility(
        visible: filled,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: child!,
      ),
      child: boundary,
    );
  }
}
