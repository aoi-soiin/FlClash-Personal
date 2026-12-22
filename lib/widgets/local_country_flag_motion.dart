part of 'local_country_flag.dart';

final _flagFlipSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 10.2 * 10.2,
  ratio: 0.78,
);

final _flagSettleSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 15.0 * 15.0,
  ratio: 0.80,
);

const _flagMotionTolerance = Tolerance(distance: 0.002, velocity: 0.01);

class _LoadedFlag {
  _LoadedFlag({
    required this.code,
    required this.asset,
    this.picture,
    this.image,
  });

  final String code;
  final LocalFlagAsset asset;
  final PictureInfo? picture;
  final ImageInfo? image;

  void dispose() {
    picture?.picture.dispose();
    image?.dispose();
  }
}

class _FlagPicturePainter extends CustomPainter {
  const _FlagPicturePainter(this.picture);

  final PictureInfo picture;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / picture.size.width,
      size.height / picture.size.height,
    );
    canvas.drawPicture(picture.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlagPicturePainter oldDelegate) =>
      oldDelegate.picture != picture;
}

class _FlagGlossPainter extends CustomPainter {
  const _FlagGlossPainter({
    required this.edge,
    required this.sheenPosition,
    required this.hover,
  });

  final double edge;
  final double sheenPosition;
  final double hover;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (edge > 0.02) {
      final center = sheenPosition.clamp(-0.4, 1.4);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.85, -0.55),
          end: const Alignment(0.85, 0.55),
          stops: [
            0.0,
            (center - 0.25).clamp(0.0, 1.0),
            center.clamp(0.0, 1.0),
            (center + 0.25).clamp(0.0, 1.0),
            1.0,
          ],
          colors: [
            Colors.black.withValues(alpha: 0.16 * edge),
            Colors.black.withValues(alpha: 0.04 * edge),
            Colors.white.withValues(alpha: 0.52 * edge),
            Colors.black.withValues(alpha: 0.04 * edge),
            Colors.black.withValues(alpha: 0.12 * edge),
          ],
        ).createShader(rect);
      canvas.drawRect(rect, paint);
      return;
    }
    if (hover > 0.02) {
      final center = sheenPosition.clamp(0.0, 1.0);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.85, -0.55),
          end: const Alignment(0.85, 0.55),
          stops: [
            (center - 0.28).clamp(0.0, 1.0),
            center,
            (center + 0.28).clamp(0.0, 1.0),
          ],
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.36 * hover),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect);
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_FlagGlossPainter oldDelegate) =>
      oldDelegate.edge != edge ||
      oldDelegate.sheenPosition != sheenPosition ||
      oldDelegate.hover != hover;
}

class _FlagMagneticStage extends StatefulWidget {
  const _FlagMagneticStage({
    required this.current,
    required this.size,
    required this.refreshing,
    required this.onRetire,
  });

  final _LoadedFlag current;
  final double size;
  final bool refreshing;
  final ValueChanged<_LoadedFlag> onRetire;

  @override
  State<_FlagMagneticStage> createState() => _FlagMagneticStageState();
}

class _FlagMagneticStageState extends State<_FlagMagneticStage>
    with TickerProviderStateMixin {
  late final AnimationController _seek = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final AnimationController _hoverLift = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final AnimationController _flip = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  late _LoadedFlag _shown = widget.current;
  _LoadedFlag? _outgoing;
  double _startRy = 0;
  double _startRx = 0;
  bool _flipping = false;

  @override
  void initState() {
    super.initState();
    _flip.addStatusListener(_handleFlipStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncHover();
  }

  @override
  void didUpdateWidget(_FlagMagneticStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.current, _shown)) {
      _transitionTo(widget.current);
    } else if (oldWidget.refreshing != widget.refreshing) {
      _syncHover();
    }
  }

  @override
  void dispose() {
    _flip.removeStatusListener(_handleFlipStatus);
    final outgoing = _outgoing;
    _outgoing = null;
    outgoing?.dispose();
    _seek.dispose();
    _hoverLift.dispose();
    _flip.dispose();
    super.dispose();
  }

  double get _hoverRyDeg {
    final lift = _hoverLift.value.clamp(0.0, 1.0);
    return math.sin(_seek.value * 4 * math.pi) * 14.0 * lift;
  }

  double get _hoverRxDeg {
    final lift = _hoverLift.value.clamp(0.0, 1.0);
    return math.cos(_seek.value * 2 * math.pi) * 7.0 * lift;
  }

  void _syncHover() {
    if (_flipping) {
      return;
    }
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.refreshing && !reduced) {
      if (!_seek.isAnimating) {
        _seek.repeat();
      }
      _hoverLift.animateWith(
        SpringSimulation(
          _flagSettleSpring,
          _hoverLift.value,
          1.0,
          _hoverLift.velocity,
          tolerance: _flagMotionTolerance,
        ),
      );
      return;
    }
    _seek.stop();
    if (reduced) {
      _hoverLift.value = 0;
      return;
    }
    if (_hoverLift.value.abs() > 0.002 || _hoverLift.isAnimating) {
      _hoverLift.animateWith(
        SpringSimulation(
          _flagSettleSpring,
          _hoverLift.value,
          0.0,
          _hoverLift.velocity,
          tolerance: _flagMotionTolerance,
        ),
      );
    }
  }

  void _transitionTo(_LoadedFlag next) {
    final previous = _shown;
    if (previous.asset.path == next.asset.path) {
      _shown = next;
      widget.onRetire(previous);
      _syncHover();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      final stale = _outgoing;
      _outgoing = null;
      _flipping = false;
      _shown = next;
      _flip.value = 1;
      _hoverLift.value = 0;
      _seek.stop();
      if (stale != null) widget.onRetire(stale);
      widget.onRetire(previous);
      return;
    }
    final keepExistingOutgoing =
        _flipping && _outgoing != null && _flip.value < 0.05;
    if (keepExistingOutgoing) {
      widget.onRetire(previous);
      _shown = next;
    } else {
      final stale = _outgoing;
      _startRy = _flipping ? 0 : _hoverRyDeg;
      _startRx = _flipping ? 0 : _hoverRxDeg;
      _outgoing = previous;
      _shown = next;
      if (stale != null) widget.onRetire(stale);
    }
    _flipping = true;
    _seek.stop();
    _hoverLift.stop();
    _hoverLift.value = 0;
    _flip.value = 0;
    _flip.animateWith(
      SpringSimulation(
        _flagFlipSpring,
        0,
        1,
        0,
        tolerance: _flagMotionTolerance,
      ),
    );
  }

  void _handleFlipStatus(AnimationStatus status) {
    if (!status.isAnimating && _flipping) {
      final retired = _outgoing;
      _outgoing = null;
      _flipping = false;
      if (retired != null) {
        widget.onRetire(retired);
      }
      if (mounted) {
        setState(() {});
        _syncHover();
      }
    }
  }

  Widget _buildFlagGraphic(_LoadedFlag loaded) {
    final flag = loaded.asset;
    final size = widget.size;
    final scale = math.min(
      size / flag.width,
      size * _flagHeightFraction / flag.height,
    );
    final canvasWidth = flag.canvasWidth * scale;
    final canvasHeight = flag.canvasHeight * scale;
    final Widget art;
    if (loaded.picture case final picture?) {
      art = SizedBox(
        width: canvasWidth,
        height: canvasHeight,
        child: CustomPaint(painter: _FlagPicturePainter(picture)),
      );
    } else {
      art = RawImage(
        image: loaded.image!.image,
        scale: loaded.image!.scale,
        width: canvasWidth,
        height: canvasHeight,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      );
    }
    return SizedBox(
      width: flag.width * scale,
      height: flag.height * scale,
      child: Stack(
        children: [
          Positioned(
            left: -flag.left * scale,
            top: -flag.top * scale,
            width: canvasWidth,
            height: canvasHeight,
            child: art,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final motion = Listenable.merge([_seek, _hoverLift, _flip]);
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: Center(
          child: AnimatedBuilder(
            animation: motion,
            builder: (context, _) {
              final double ryDeg;
              final double rxDeg;
              final double scale;
              final double dy;
              final double liftShadow;
              final double edgeGloss;
              final double hoverGloss;
              final double sheenPos;
              final _LoadedFlag face;

              if (_flipping && _outgoing != null) {
                final p = _flip.value;
                final clamped = p.clamp(0.0, 1.0);
                final deg = _startRy + (180.0 - _startRy) * p;
                final pastMid = deg >= 90.0;
                face = pastMid ? _shown : _outgoing!;
                ryDeg = pastMid ? deg - 180.0 : deg;
                final wave = math.sin(clamped * math.pi);
                rxDeg = _startRx * (1 - clamped) + 8.5 * wave;
                final fall = clamped < 0.72
                    ? 1.0
                    : (1.0 - (clamped - 0.72) / 0.28).clamp(0.0, 1.0);
                final swell = fall * (0.08 + 0.10 * wave);
                scale = 1.0 + swell;
                dy = -1.8 * fall;
                liftShadow = (swell / 0.16).clamp(0.0, 1.0);
                edgeGloss = wave;
                hoverGloss = 0;
                sheenPos = -0.2 + p * 1.4;
              } else {
                face = _shown;
                final lift = _hoverLift.value.clamp(0.0, 1.0);
                ryDeg = _hoverRyDeg;
                rxDeg = _hoverRxDeg;
                scale = 1.0 + 0.08 * lift;
                dy = -1.5 * lift;
                liftShadow = lift;
                edgeGloss = 0;
                hoverGloss = lift;
                sheenPos = 0.5 + (ryDeg / 14.0) * 0.35;
              }

              final perspective = 1.0 / math.max(widget.size * 3.8, 120.0);
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, perspective)
                ..translateByDouble(0.0, dy, 0.0, 1.0)
                ..scaleByDouble(scale, scale, 1.0, 1.0)
                ..rotateX(rxDeg * math.pi / 180)
                ..rotateY(ryDeg * math.pi / 180);

              final shadowAlpha = (0.24 * liftShadow).clamp(0.0, 0.28);
              final card = DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppShape.all(_flagCorner),
                  shadows: liftShadow > 0.02
                      ? [
                          BoxShadow(
                            color: context.colorScheme.shadow.withValues(
                              alpha: shadowAlpha,
                            ),
                            blurRadius: 10 * liftShadow,
                            offset: Offset(0, 5 * liftShadow),
                          ),
                        ]
                      : null,
                ),
                child: ClipRSuperellipse(
                  borderRadius: AppRadius.all(_flagCorner),
                  child: CustomPaint(
                    foregroundPainter: (edgeGloss > 0.02 || hoverGloss > 0.02)
                        ? _FlagGlossPainter(
                            edge: edgeGloss,
                            sheenPosition: sheenPos,
                            hover: hoverGloss,
                          )
                        : null,
                    child: _buildFlagGraphic(face),
                  ),
                ),
              );

              return Semantics(
                label: widget.current.code,
                image: true,
                child: Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: card,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PlaceholderPulse extends StatefulWidget {
  const _PlaceholderPulse({required this.child});

  final Widget child;

  @override
  State<_PlaceholderPulse> createState() => _PlaceholderPulseState();
}

class _PlaceholderPulseState extends State<_PlaceholderPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulse,
        child: widget.child,
        builder: (_, child) {
          final opacity =
              0.55 + 0.45 * Curves.easeInOutSine.transform(_pulse.value);
          return Opacity(opacity: opacity, child: child);
        },
      ),
    );
  }
}
