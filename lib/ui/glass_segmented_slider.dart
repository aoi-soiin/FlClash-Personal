import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

const double _trackInset = 3;
const double _liftGrowth = 16;
const double _jellyStretch = 0.13;
const double _jellySquash = 0.08;
const double _jellySpeed = 3.2;
const double _jellyBrake = 26;
const double _jellyAspect = 0.72;
const double _jellyRest = 2e-3;
const double _overdrag = 0.16;
const double _liftSnap = 0.92;
const double _liftRelease = 0.06;
const double _lensMagnify = 0.14;
const double _activeContentScale = 0.05;
const double _flingLeadSeconds = 0.1;

final _followSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 920,
  ratio: 0.88,
);
final _travelSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 380),
  bounce: 0.18,
);
final _liftSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 220),
);
final _jellySpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 140,
  ratio: 0.48,
);

double _rubberBand(double overshoot, double limit) {
  final pull = 1 - 1 / (overshoot.abs() * 0.55 / limit + 1);
  return limit * pull * overshoot.sign;
}

double _saturate(double value) => 1 - 2 / (math.exp(2 * value) + 1);

Rect _resolvedLensRect(Rect rect, Size size, TextDirection textDirection) =>
    textDirection == TextDirection.ltr
    ? rect
    : Rect.fromLTRB(
        size.width - rect.right,
        rect.top,
        size.width - rect.left,
        rect.bottom,
      );

LiquidGlassStyle _backdropLensStyle(ColorScheme colorScheme) {
  final dark = colorScheme.brightness == Brightness.dark;
  return LiquidGlassStyle(
    tint: Colors.transparent,
    blur: 0,
    refraction: 14,
    bevel: 11.5,
    saturation: 1.18,
    brightness: dark ? 1.24 : 1.02,
    rim: dark ? 0.34 : 0.65,
    rimWidth: 1.3,
    rimTail: 0.22,
    rimFocus: 0.25,
    rimAdded: 0.36,
    endShade: 0.04,
    dispersion: 0,
    rimBlur: 1.4,
    hairline: dark ? 0.28 : 0.32,
  );
}

LiquidGlassStyle _contentLensStyle(ColorScheme colorScheme) {
  final dark = colorScheme.brightness == Brightness.dark;
  return LiquidGlassStyle(
    tint: Colors.transparent,
    blur: 0,
    refraction: 16,
    bevel: 12,
    saturation: 1,
    brightness: dark ? 1.24 : 1,
    rim: 0,
    dispersion: 0,
    rimBlur: 1.6,
  );
}

class GlassSegmentedOption<T> {
  const GlassSegmentedOption({
    required this.value,
    required this.label,
    this.glyph,
  });

  final T value;
  final String label;
  final Glyph? glyph;
}

class GlassSegmentedSlider<T> extends StatefulWidget {
  const GlassSegmentedSlider({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 52,
    this.trackColor,
    this.labelStyle,
  });

  final List<GlassSegmentedOption<T>> options;
  final T value;
  final ValueChanged<T>? onChanged;
  final double height;
  final Color? trackColor;
  final TextStyle? labelStyle;

  @override
  State<GlassSegmentedSlider<T>> createState() =>
      _GlassSegmentedSliderState<T>();
}

class _GlassSegmentedSliderState<T> extends State<GlassSegmentedSlider<T>>
    with TickerProviderStateMixin {
  late final _Spring _pos = _Spring(this, _selectedIndex.toDouble());
  late final _Spring _lift = _Spring(this, 0);
  late final _Spring _jelly = _Spring(this, 0, rest: _jellyRest);
  late final Listenable _motion = Listenable.merge([_pos, _lift, _jelly]);

  bool _reduceMotion = false;
  bool _holding = false;
  bool _dragging = false;
  bool _dropping = false;
  bool _pointerCancelled = false;
  int? _activePointer;
  int? _dragIndex;
  double _trackWidth = 0;

  int get _lastIndex => math.max(0, widget.options.length - 1);

  int get _selectedIndex {
    final index = widget.options.indexWhere(
      (option) => option.value == widget.value,
    );
    return index < 0 ? 0 : index;
  }

  double get _innerWidth => math.max(0.0, _trackWidth - _trackInset * 2);

  double get _cellWidth =>
      widget.options.isEmpty ? 0 : _innerWidth / widget.options.length;

  @override
  void initState() {
    super.initState();
    _pos
      ..addListener(_wobble)
      ..addListener(_dropLift);
    _lift.addListener(_dropLift);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _settleInstant(_selectedIndex.toDouble());
    }
  }

  @override
  void didUpdateWidget(GlassSegmentedSlider<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _selectedIndex.toDouble();
    if (_dragging) {
      return;
    }
    if (_reduceMotion) {
      _settleInstant(target);
      return;
    }
    if ((_pos.target - target).abs() > 1e-4) {
      _pos.springTo(target, _travelSpring);
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    _lift.dispose();
    _jelly.dispose();
    super.dispose();
  }

  void _settleInstant(double target) {
    _holding = false;
    _dragging = false;
    _dropping = false;
    _dragIndex = null;
    _pos.jumpTo(target);
    _lift.jumpTo(0);
    _jelly.jumpTo(0);
  }

  void _wobble() {
    if (_reduceMotion) {
      return;
    }
    final velocity = _pos.velocity;
    final braking = math.max(0.0, -_pos.acceleration * velocity.sign);
    final target =
        _jellyStretch * _saturate(velocity.abs() / _jellySpeed) -
        _jellySquash * _saturate(braking / _jellyBrake);
    if ((target - _jelly.target).abs() > 1e-4 ||
        (target == 0 && _jelly.target != 0)) {
      _jelly.springTo(target, _jellySpring);
    }
  }

  void _dropLift() {
    if (!_dropping || _dragging || _holding || _lift.value < _liftSnap) {
      return;
    }
    if ((_pos.target - _pos.value).abs() > _liftRelease) {
      return;
    }
    _dropping = false;
    _lift.springTo(0, _liftSpring);
  }

  double _positionAt(Offset localPosition) {
    final count = widget.options.length;
    if (count <= 1 || _innerWidth <= 0) {
      return 0;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dx = rtl ? _trackWidth - localPosition.dx : localPosition.dx;
    final cell = _cellWidth;
    final raw = (dx - _trackInset - cell / 2) / cell;
    if (raw < 0) {
      return _rubberBand(raw, _overdrag);
    }
    if (raw > _lastIndex) {
      return _lastIndex + _rubberBand(raw - _lastIndex, _overdrag);
    }
    return raw;
  }

  int _indexAt(double position) => position.round().clamp(0, _lastIndex);

  void _activate(int index, {required bool withLens}) {
    if (widget.onChanged == null || widget.options.isEmpty) {
      return;
    }
    final clamped = index.clamp(0, _lastIndex);
    final changed = clamped != _selectedIndex;
    if (_reduceMotion) {
      _settleInstant(clamped.toDouble());
      if (changed) {
        widget.onChanged!(widget.options[clamped].value);
      }
      return;
    }
    _holding = false;
    _dragging = false;
    _dragIndex = null;
    if (withLens) {
      _dropping = true;
      if (_lift.target < 1 && _lift.value < _liftSnap) {
        _lift.springTo(1, _liftSpring);
      }
    }
    _pos.springTo(clamped.toDouble(), _travelSpring);
    if (withLens) {
      _dropLift();
    }
    if (changed) {
      HapticFeedback.selectionClick();
      widget.onChanged!(widget.options[clamped].value);
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointer = event.pointer;
    _pointerCancelled = false;
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer == _activePointer) {
      _pointerCancelled = true;
      _activePointer = null;
    }
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.onChanged == null || widget.options.isEmpty || _reduceMotion) {
      return;
    }
    _holding = true;
    _dropping = false;
    _lift.springTo(1, _liftSpring);
  }

  void _handleTapUp(TapUpDetails details) {
    if (widget.onChanged == null || widget.options.isEmpty) {
      return;
    }
    final index = _indexAt(_positionAt(details.localPosition));
    _activate(index, withLens: true);
  }

  void _handleTapCancel() {
    _holding = false;
    if (_dragging) {
      return;
    }
    _dropping = false;
    if (_lift.value > 0 || _lift.target > 0) {
      _lift.springTo(0, _liftSpring);
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (widget.onChanged == null || widget.options.isEmpty) {
      return;
    }
    _holding = false;
    _dragging = true;
    _dropping = false;
    final pos = _positionAt(details.localPosition);
    _dragIndex = _indexAt(pos);
    if (_reduceMotion) {
      _pos.jumpTo(pos.clamp(0.0, _lastIndex.toDouble()));
      return;
    }
    _lift.springTo(1, _liftSpring);
    _pos.springTo(pos, _followSpring);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_dragging || widget.options.isEmpty) {
      return;
    }
    final pos = _positionAt(details.localPosition);
    final index = _indexAt(pos);
    if (index != _dragIndex) {
      HapticFeedback.selectionClick();
      _dragIndex = index;
    }
    if (_reduceMotion) {
      _pos.jumpTo(pos.clamp(0.0, _lastIndex.toDouble()));
      return;
    }
    _pos.springTo(pos, _followSpring);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_dragging || widget.options.isEmpty) {
      return;
    }
    if (_pointerCancelled) {
      _pointerCancelled = false;
      _handleDragCancel();
      return;
    }
    final velocityX = details.primaryVelocity ?? 0;
    final direction = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    final cell = _cellWidth;
    final lead = cell > 0
        ? velocityX / cell * direction * _flingLeadSeconds
        : 0.0;
    final base = _indexAt(_pos.target);
    final target = (_pos.target + lead)
        .round()
        .clamp(base - 1, base + 1)
        .clamp(0, _lastIndex);
    _dragging = false;
    _dragIndex = null;
    if (_reduceMotion) {
      _settleInstant(target.toDouble());
      if (target != _selectedIndex) {
        widget.onChanged?.call(widget.options[target].value);
      }
      return;
    }
    _dropping = true;
    _pos.springTo(target.toDouble(), _travelSpring);
    _dropLift();
    if (target != _selectedIndex) {
      widget.onChanged?.call(widget.options[target].value);
    }
  }

  void _handleDragCancel() {
    if (!_dragging) {
      return;
    }
    _dragging = false;
    _holding = false;
    _dropping = false;
    _dragIndex = null;
    if (_reduceMotion) {
      _settleInstant(_selectedIndex.toDouble());
      return;
    }
    _pos.springTo(_selectedIndex.toDouble(), _travelSpring);
    _lift.springTo(0, _liftSpring);
  }

  Rect _thumbRect() {
    final cell = _cellWidth;
    final innerHeight = math.max(0.0, widget.height - _trackInset * 2);
    final lift = _lift.value.clamp(0.0, 1.0);
    final stretch = _jelly.value;
    final growth = _liftGrowth * lift;
    final width = math.max(0.0, (cell + growth) * (1 + stretch));
    final height = math.max(
      0.0,
      (innerHeight + growth) * (1 - stretch * _jellyAspect),
    );
    final centerX = _trackInset + (_pos.value + 0.5) * cell;
    return Rect.fromLTWH(
      centerX - width / 2,
      (widget.height - height) / 2,
      width,
      height,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty) {
      return SizedBox(height: widget.height);
    }
    final enabled = widget.onChanged != null;
    final colorScheme = context.colorScheme;
    final glass = LiquidGlassScope.of(context);
    final ultra =
        LiquidGlassScope.qualityOf(context) == LiquidGlassQuality.ultra;
    final textDirection = Directionality.of(context);
    final hasGlyph = widget.options.any((option) => option.glyph != null);
    final labelStyle =
        widget.labelStyle ??
        (hasGlyph ? AppTextStyle.footnote : AppTextStyle.subheadline).of(
          context,
          emphasized: true,
        );
    final trackColor =
        widget.trackColor ??
        colorScheme.surfaceContainerHighest.withValues(
          alpha: glass ? 0.56 : 0.78,
        );
    final selectedIndex = _selectedIndex;

    return RepaintBoundary(
      child: Listener(
        onPointerDown: enabled ? _handlePointerDown : null,
        onPointerCancel: enabled ? _handlePointerCancel : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: enabled ? _handleTapDown : null,
          onTapUp: enabled ? _handleTapUp : null,
          onTapCancel: enabled ? _handleTapCancel : null,
          onHorizontalDragStart: enabled ? _handleDragStart : null,
          onHorizontalDragUpdate: enabled ? _handleDragUpdate : null,
          onHorizontalDragEnd: enabled ? _handleDragEnd : null,
          onHorizontalDragCancel: enabled ? _handleDragCancel : null,
          child: SizedBox(
            width: double.infinity,
            height: widget.height,
            child: LayoutBuilder(
              builder: (context, constraints) {
                _trackWidth = constraints.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: trackColor,
                          shape: AppShape.full,
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _motion,
                      builder: (context, _) {
                        final rect = _thumbRect();
                        final lift = _lift.value.clamp(0.0, 1.0);
                        return _ThumbLayer(
                          rect: rect,
                          lift: lift,
                          glass: glass,
                          textDirection: textDirection,
                        );
                      },
                    ),
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _motion,
                        builder: (context, child) {
                          if (!glass || _lift.value <= 0) {
                            return child!;
                          }
                          return ClipPath(
                            clipper: _OutsideLensClip(
                              _thumbRect(),
                              textDirection,
                            ),
                            child: child,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _trackInset,
                          ),
                          child: Row(
                            children: [
                              for (final (index, option)
                                  in widget.options.indexed)
                                Expanded(
                                  child: _SegmentItem(
                                    option: option,
                                    index: index,
                                    selected: index == selectedIndex,
                                    enabled: enabled,
                                    glass: glass,
                                    motion: _motion,
                                    pos: _pos,
                                    lift: _lift,
                                    labelStyle: labelStyle,
                                    onActivate: () =>
                                        _activate(index, withLens: false),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (glass)
                      AnimatedBuilder(
                        animation: _motion,
                        builder: (context, _) {
                          final lift = _lift.value.clamp(0.0, 1.0);
                          if (lift <= 0) {
                            return const SizedBox.shrink();
                          }
                          return _LensContent(
                            rect: _thumbRect(),
                            lift: lift,
                            warp: ultra,
                            textDirection: textDirection,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: _trackInset,
                              ),
                              child: Row(
                                children: [
                                  for (final option in widget.options)
                                    Expanded(
                                      child: _LensedSegmentVisual(
                                        option: option,
                                        lift: lift,
                                        labelStyle: labelStyle,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ThumbLayer extends StatelessWidget {
  const _ThumbLayer({
    required this.rect,
    required this.lift,
    required this.glass,
    required this.textDirection,
  });

  final Rect rect;
  final double lift;
  final bool glass;
  final TextDirection textDirection;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final shadows = _thumbShadows(colorScheme, dark: dark, lift: lift);

    if (!glass) {
      final restColor = dark
          ? colorScheme.surfaceContainerHighest
          : colorScheme.surfaceBright;
      final fill = Color.alphaBlend(
        colorScheme.onSurface.withValues(alpha: (dark ? 0.07 : 0.02) * lift),
        restColor,
      );
      return Positioned.directional(
        textDirection: textDirection,
        start: rect.left,
        top: rect.top,
        width: rect.width,
        height: rect.height,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: fill,
              shape: AppShape.full,
              shadows: shadows,
            ),
          ),
        ),
      );
    }

    final activeLens = lift > 0;
    final restOpacity = (1 - lift * 2.2).clamp(0.0, 1.0);
    final Widget? platter = restOpacity > 0.005
        ? DecoratedBox(
            decoration: ShapeDecoration(
              shape: AppShape.full,
              shadows: activeLens ? null : shadows,
            ),
            child: CustomPaint(
              painter: _GlassPlatterPainter(
                surfaceBright: colorScheme.surfaceBright,
                dark: dark,
                opacity: restOpacity,
              ),
            ),
          )
        : null;

    // Mount LiquidGlass only while lifted so resting frames avoid backdrop capture.
    return Positioned.directional(
      textDirection: textDirection,
      start: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: IgnorePointer(
        child: activeLens
            ? LiquidGlass(
                style: _backdropLensStyle(colorScheme).scale(lift),
                shadows: shadows,
                child: platter,
              )
            : (platter ?? const SizedBox.expand()),
      ),
    );
  }

  static List<BoxShadow> _thumbShadows(
    ColorScheme colorScheme, {
    required bool dark,
    required double lift,
  }) => [
    BoxShadow(
      color: colorScheme.shadow.withValues(
        alpha: (dark ? 0.24 : 0.09) + (dark ? 0.12 : 0.07) * lift,
      ),
      blurRadius: 10 + 8 * lift,
      offset: Offset(0, 3 + 4 * lift),
    ),
  ];
}

class _LensContent extends StatelessWidget {
  const _LensContent({
    required this.rect,
    required this.lift,
    required this.warp,
    required this.textDirection,
    required this.child,
  });

  final Rect rect;
  final double lift;
  final bool warp;
  final TextDirection textDirection;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clipper = _InsideLensClip(rect, textDirection);
    if (!warp) {
      return Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: ClipPath(clipper: clipper, child: child),
          ),
        ),
      );
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: ClipPath(
            clipper: clipper,
            clipBehavior: Clip.antiAliasWithSaveLayer,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: child),
                Positioned.directional(
                  textDirection: textDirection,
                  start: rect.left,
                  top: rect.top,
                  width: rect.width,
                  height: rect.height,
                  child: LiquidGlass(
                    style: _contentLensStyle(context.colorScheme).scale(lift),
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

class _InsideLensClip extends CustomClipper<Path> {
  const _InsideLensClip(this.rect, this.textDirection);

  final Rect rect;
  final TextDirection textDirection;

  @override
  Path getClip(Size size) =>
      AppShape.full.getOuterPath(_resolvedLensRect(rect, size, textDirection));

  @override
  bool shouldReclip(_InsideLensClip oldClipper) =>
      rect != oldClipper.rect || textDirection != oldClipper.textDirection;
}

class _OutsideLensClip extends CustomClipper<Path> {
  const _OutsideLensClip(this.rect, this.textDirection);

  final Rect rect;
  final TextDirection textDirection;

  @override
  Path getClip(Size size) {
    final lens = _resolvedLensRect(rect, size, textDirection);
    final outer = (Offset.zero & size).expandToInclude(lens).inflate(16);
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outer)
      ..addPath(AppShape.full.getOuterPath(lens), Offset.zero);
  }

  @override
  bool shouldReclip(_OutsideLensClip oldClipper) =>
      rect != oldClipper.rect || textDirection != oldClipper.textDirection;
}

class _LensedSegmentVisual<T> extends StatelessWidget {
  const _LensedSegmentVisual({
    required this.option,
    required this.lift,
    required this.labelStyle,
    required this.color,
  });

  final GlassSegmentedOption<T> option;
  final double lift;
  final TextStyle labelStyle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final glyph = option.glyph;
    return Transform.scale(
      scale: 1 + _lensMagnify * lift,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: glyph == null ? 8 : 4),
        child: glyph == null
            ? Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    option.label,
                    maxLines: 1,
                    style: labelStyle.copyWith(color: color),
                  ),
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 2,
                children: [
                  GlyphIcon(glyph, size: 18, color: color),
                  Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle.copyWith(color: color),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GlassPlatterPainter extends CustomPainter {
  const _GlassPlatterPainter({
    required this.surfaceBright,
    required this.dark,
    required this.opacity,
  });

  final Color surfaceBright;
  final bool dark;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0) {
      return;
    }
    final rect = Offset.zero & size;
    final shape = AppRadius.all(size.shortestSide / 2).toRSuperellipse(rect);

    final fillColors = dark
        ? [
            Colors.white.withValues(alpha: 0.17 * opacity),
            Colors.white.withValues(alpha: 0.10 * opacity),
            Colors.white.withValues(alpha: 0.13 * opacity),
          ]
        : [
            surfaceBright.withValues(alpha: 0.86 * opacity),
            surfaceBright.withValues(alpha: 0.68 * opacity),
            surfaceBright.withValues(alpha: 0.76 * opacity),
          ];
    canvas.drawRSuperellipse(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fillColors,
          stops: const [0, 0.52, 1],
        ).createShader(rect),
    );

    final rimColors = dark
        ? [
            Colors.white.withValues(alpha: 0.36 * opacity),
            Colors.white.withValues(alpha: 0.08 * opacity),
            Colors.white.withValues(alpha: 0.22 * opacity),
          ]
        : [
            Colors.white.withValues(alpha: 0.94 * opacity),
            Colors.white.withValues(alpha: 0.34 * opacity),
            Colors.white.withValues(alpha: 0.72 * opacity),
          ];
    canvas.drawRSuperellipse(
      shape.deflate(0.55),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: rimColors,
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassPlatterPainter oldDelegate) =>
      surfaceBright != oldDelegate.surfaceBright ||
      dark != oldDelegate.dark ||
      opacity != oldDelegate.opacity;
}

class _SegmentItem<T> extends StatefulWidget {
  const _SegmentItem({
    required this.option,
    required this.index,
    required this.selected,
    required this.enabled,
    required this.glass,
    required this.motion,
    required this.pos,
    required this.lift,
    required this.labelStyle,
    required this.onActivate,
  });

  final GlassSegmentedOption<T> option;
  final int index;
  final bool selected;
  final bool enabled;
  final bool glass;
  final Listenable motion;
  final ValueListenable<double> pos;
  final ValueListenable<double> lift;
  final TextStyle labelStyle;
  final VoidCallback onActivate;

  @override
  State<_SegmentItem<T>> createState() => _SegmentItemState<T>();
}

class _SegmentItemState<T> extends State<_SegmentItem<T>> {
  late final Map<Type, Action<Intent>> _actions = {
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (_) {
        widget.onActivate();
        return null;
      },
    ),
  };
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final unselectedColor = colorScheme.onSurfaceVariant;
    final selectedColor = colorScheme.primary;

    return FocusableActionDetector(
      enabled: widget.enabled,
      actions: _actions,
      mouseCursor: widget.enabled
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      child: Semantics(
        container: true,
        button: true,
        selected: widget.selected,
        inMutuallyExclusiveGroup: true,
        enabled: widget.enabled,
        label: widget.option.label,
        excludeSemantics: true,
        onTap: widget.enabled ? widget.onActivate : null,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: AppShape.full.copyWith(
              side: _focused ? focusRingSide(colorScheme) : BorderSide.none,
            ),
          ),
          child: AnimatedBuilder(
            animation: widget.motion,
            builder: (context, _) {
              final lift = widget.lift.value.clamp(0.0, 1.0);
              final lensedOutside = widget.glass && lift > 0;
              final focus = lensedOutside
                  ? 0.0
                  : (1 - (widget.pos.value - widget.index).abs()).clamp(
                      0.0,
                      1.0,
                    );
              final foreground = Color.lerp(
                unselectedColor,
                selectedColor,
                focus,
              )!;
              final scale = lensedOutside
                  ? 1.0
                  : 1 + _activeContentScale * focus * lift;
              final glyph = widget.option.glyph;
              return Transform.scale(
                scale: scale,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: glyph == null ? 8 : 4,
                  ),
                  child: glyph == null
                      ? Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.option.label,
                              maxLines: 1,
                              style: widget.labelStyle.copyWith(
                                color: foreground,
                              ),
                            ),
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 2,
                          children: [
                            GlyphIcon(glyph, size: 18, color: foreground),
                            Text(
                              widget.option.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: widget.labelStyle.copyWith(
                                color: foreground,
                              ),
                            ),
                          ],
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// Retargets a live spring on every pointer move without restarting its ticker.
class _Spring extends ChangeNotifier implements ValueListenable<double> {
  _Spring(TickerProvider vsync, this._value, {this.rest = 1e-3}) {
    _ticker = vsync.createTicker(_tick);
  }

  final double rest;

  late final Ticker _ticker;
  double _value;
  double _target = 0;
  SpringSimulation? _simulation;
  SpringDescription? _spring;
  double _now = 0;
  double _start = 0;

  @override
  double get value => _value;

  double get target => _simulation == null ? _value : _target;

  double get velocity => _simulation?.dx(_now - _start) ?? 0;

  double get acceleration {
    final spring = _spring;
    if (_simulation == null || spring == null) {
      return 0;
    }
    return (spring.stiffness * (_target - _value) - spring.damping * velocity) /
        spring.mass;
  }

  void springTo(double target, SpringDescription spring) {
    _simulation = SpringSimulation(
      spring,
      _value,
      target,
      velocity,
      tolerance: Tolerance(
        distance: rest,
        velocity: rest * math.sqrt(spring.stiffness / spring.mass),
      ),
    );
    _spring = spring;
    _target = target;
    if (_ticker.isActive) {
      _start = _now;
      return;
    }
    _now = _start = 0;
    _ticker.start();
  }

  void jumpTo(double value) {
    _simulation = null;
    _ticker.stop();
    _value = value;
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final simulation = _simulation!;
    final time = _now - _start;
    if (simulation.isDone(time)) {
      _value = _target;
      _simulation = null;
      _ticker.stop();
    } else {
      _value = simulation.x(time);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
