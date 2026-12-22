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

sealed class _FlagStageFace {
  const _FlagStageFace();
}

class _LoadedFlag extends _FlagStageFace {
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
  var _disposed = false;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    picture?.picture.dispose();
    image?.dispose();
  }
}

class _SignalCardFace extends _FlagStageFace {
  const _SignalCardFace({required this.probing});

  final bool probing;

  @override
  bool operator ==(Object other) =>
      other is _SignalCardFace && other.probing == probing;

  @override
  int get hashCode => probing.hashCode;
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

class _SignalCardPainter extends CustomPainter {
  const _SignalCardPainter({
    required this.probing,
    required this.wave,
    required this.reduced,
    required this.primary,
    required this.error,
    required this.muted,
  });

  final bool probing;
  final double wave;
  final bool reduced;
  final Color primary;
  final Color error;
  final Color muted;

  static const _failedFractions = [0.23, 0.37, 0.50];
  static const _probingFractions = [0.34, 0.44, 0.54];
  static const _phaseOffsets = [0.0, 0.15, 0.30];

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = (size.width * 0.082).clamp(2.8, 4.2);
    final gap = barWidth;
    final totalWidth = barWidth * 3 + gap * 2;
    final startX = (size.width - totalWidth) / 2 + barWidth / 2;
    final baselineY = size.height * 0.75;
    final paint = Paint()
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < 3; i++) {
      final cx = startX + i * (barWidth + gap);
      final double barHeight;
      if (probing) {
        final double factor;
        final double alpha;
        if (reduced) {
          factor = 0.78;
          alpha = 0.85;
        } else {
          final phase = (wave - _phaseOffsets[i]) % 1.0;
          final s = 0.5 - 0.5 * math.cos(phase * 2 * math.pi);
          factor = 0.42 + 0.58 * s;
          alpha = 0.45 + 0.55 * s;
        }
        barHeight = size.height * _probingFractions[i] * factor;
        paint.color = primary.withValues(alpha: alpha);
      } else {
        barHeight = size.height * _failedFractions[i];
        paint.color = i == 0 ? error : muted;
      }
      final clamped = math.max(barHeight, barWidth);
      final yBottom = baselineY - barWidth / 2;
      final yTop = baselineY - clamped + barWidth / 2;
      canvas.drawLine(Offset(cx, yBottom), Offset(cx, yTop), paint);
    }
  }

  @override
  bool shouldRepaint(_SignalCardPainter oldDelegate) =>
      oldDelegate.probing != probing ||
      oldDelegate.wave != wave ||
      oldDelegate.reduced != reduced ||
      oldDelegate.primary != primary ||
      oldDelegate.error != error ||
      oldDelegate.muted != muted;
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

typedef _StageFrame = ({
  _FlagStageFace face,
  double ryDeg,
  double rxDeg,
  double scale,
  double dx,
  double dy,
  double liftShadow,
  double edgeGloss,
  double hoverGloss,
  double sheenPos,
  double signalTint,
});

class _FlagMagneticStage extends StatefulWidget {
  const _FlagMagneticStage({
    required this.current,
    required this.size,
    required this.refreshing,
    required this.onRetire,
  });

  final _FlagStageFace current;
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
  late final AnimationController _signalWave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );

  late _FlagStageFace _shown = widget.current;
  _FlagStageFace? _outgoing;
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
    _syncSignalWave();
  }

  @override
  void didUpdateWidget(_FlagMagneticStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.current, _shown) && widget.current != _shown) {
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
    if (outgoing is _LoadedFlag) outgoing.dispose();
    _seek.dispose();
    _hoverLift.dispose();
    _flip.dispose();
    _signalWave.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _retireIfLoaded(_FlagStageFace? face) {
    if (face is _LoadedFlag) {
      widget.onRetire(face);
    }
  }

  double get _hoverRyDeg {
    final lift = _hoverLift.value.clamp(0.0, 1.0);
    return math.sin(_seek.value * 4 * math.pi) * 14.0 * lift;
  }

  double get _hoverRxDeg {
    final lift = _hoverLift.value.clamp(0.0, 1.0);
    return math.cos(_seek.value * 2 * math.pi) * 7.0 * lift;
  }

  void _syncSignalWave() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final probingFace = switch (_shown) {
      _SignalCardFace(:final probing) => probing,
      _LoadedFlag() => false,
    };
    if (probingFace && !reduced) {
      if (!_signalWave.isAnimating) {
        _signalWave.repeat();
      }
      return;
    }
    _signalWave.stop();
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

  void _transitionTo(_FlagStageFace next) {
    final previous = _shown;
    if (previous is _LoadedFlag &&
        next is _LoadedFlag &&
        previous.asset.path == next.asset.path) {
      _shown = next;
      widget.onRetire(previous);
      _syncHover();
      return;
    }
    if (previous is _SignalCardFace && next is _SignalCardFace) {
      _shown = next;
      final reduced = MediaQuery.disableAnimationsOf(context);
      _syncSignalWave();
      _syncHover();
      if (previous.probing && !next.probing && !reduced) {
        _shake.forward(from: 0);
        unawaited(HapticFeedback.lightImpact());
      } else {
        _shake.stop();
        _shake.value = 1;
      }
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
      _shake.stop();
      _shake.value = 1;
      _retireIfLoaded(stale);
      _retireIfLoaded(previous);
      _syncSignalWave();
      return;
    }
    final keepExistingOutgoing =
        _flipping && _outgoing != null && _flip.value < 0.05;
    if (keepExistingOutgoing) {
      _retireIfLoaded(previous);
      _shown = next;
    } else {
      final stale = _outgoing;
      _startRy = _flipping ? 0 : _hoverRyDeg;
      _startRx = _flipping ? 0 : _hoverRxDeg;
      _outgoing = previous;
      _shown = next;
      _retireIfLoaded(stale);
    }
    if (previous is _LoadedFlag && next is _SignalCardFace && !next.probing) {
      unawaited(HapticFeedback.lightImpact());
    }
    _flipping = true;
    _seek.stop();
    _hoverLift.stop();
    _hoverLift.value = 0;
    _shake.stop();
    _shake.value = 1;
    _syncSignalWave();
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
      _retireIfLoaded(retired);
      if (mounted) {
        setState(() {});
        _syncHover();
        _syncSignalWave();
      }
    }
  }

  _StageFrame _computeFrame(bool reduced) {
    if (_flipping && _outgoing != null) {
      final p = _flip.value;
      final clamped = p.clamp(0.0, 1.0);
      final deg = _startRy + (180.0 - _startRy) * p;
      final pastMid = deg >= 90.0;
      final wave = math.sin(clamped * math.pi);
      final fall = clamped < 0.72
          ? 1.0
          : (1.0 - (clamped - 0.72) / 0.28).clamp(0.0, 1.0);
      final swell = fall * (0.08 + 0.10 * wave);
      return (
        face: pastMid ? _shown : _outgoing!,
        ryDeg: pastMid ? deg - 180.0 : deg,
        rxDeg: _startRx * (1 - clamped) + 8.5 * wave,
        scale: 1.0 + swell,
        dx: 0.0,
        dy: -1.8 * fall,
        liftShadow: (swell / 0.16).clamp(0.0, 1.0),
        edgeGloss: wave,
        hoverGloss: 0.0,
        sheenPos: -0.2 + p * 1.4,
        signalTint: 1.0,
      );
    }
    final lift = _hoverLift.value.clamp(0.0, 1.0);
    final ryDeg = _hoverRyDeg;
    final dx = _shake.isAnimating
        ? math.sin(_shake.value * 5 * math.pi) *
              math.exp(-_shake.value * 4.5) *
              3.5
        : 0.0;
    return (
      face: _shown,
      ryDeg: ryDeg,
      rxDeg: _hoverRxDeg,
      scale: 1.0 + 0.08 * lift,
      dx: dx,
      dy: -1.5 * lift,
      liftShadow: lift,
      edgeGloss: 0.0,
      hoverGloss: lift,
      sheenPos: 0.5 + (ryDeg / 14.0) * 0.35,
      signalTint: reduced ? 1.0 : 0.35 + 0.65 * lift,
    );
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

  Widget _buildSignalCard(
    BuildContext context,
    _SignalCardFace face,
    double tint,
    bool reduced,
  ) {
    final colorScheme = context.colorScheme;
    final cardBase = SurfaceLevel.card.colorOf(colorScheme);
    final failedFill = Color.alphaBlend(
      colorScheme.onSurface.withValues(alpha: 0.07),
      cardBase,
    );
    final probingFill = Color.alphaBlend(
      colorScheme.primary.withValues(alpha: 0.11),
      cardBase,
    );
    final failedStroke = colorScheme.onSurface.withValues(alpha: 0.12);
    final probingStroke = colorScheme.primary.withValues(alpha: 0.24);
    final blend = face.probing ? tint.clamp(0.0, 1.0) : 0.0;
    final width = widget.size;
    final height = widget.size * _flagHeightFraction;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: Color.lerp(failedFill, probingFill, blend),
        shape: AppShape.all(_flagCorner).copyWith(
          side: BorderSide(
            color: Color.lerp(failedStroke, probingStroke, blend)!,
            width: 0.75,
          ),
        ),
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _SignalCardPainter(
            probing: face.probing,
            wave: _signalWave.value,
            reduced: reduced,
            primary: colorScheme.primary,
            error: colorScheme.error.withValues(alpha: 0.82),
            muted: colorScheme.onSurface.withValues(alpha: 0.16),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final motion = Listenable.merge([
      _seek,
      _hoverLift,
      _flip,
      _signalWave,
      _shake,
    ]);
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: Center(
          child: AnimatedBuilder(
            animation: motion,
            builder: (context, _) {
              final frame = _computeFrame(reduced);
              final perspective = 1.0 / math.max(widget.size * 3.8, 120.0);
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, perspective)
                ..translateByDouble(frame.dx, frame.dy, 0.0, 1.0)
                ..scaleByDouble(frame.scale, frame.scale, 1.0, 1.0)
                ..rotateX(frame.rxDeg * math.pi / 180)
                ..rotateY(frame.ryDeg * math.pi / 180);

              final shadowAlpha = (0.24 * frame.liftShadow).clamp(0.0, 0.28);
              final faceWidget = switch (frame.face) {
                final _LoadedFlag flag => _buildFlagGraphic(flag),
                final _SignalCardFace signal => _buildSignalCard(
                  context,
                  signal,
                  frame.signalTint,
                  reduced,
                ),
              };
              final card = DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppShape.all(_flagCorner),
                  shadows: frame.liftShadow > 0.02
                      ? [
                          BoxShadow(
                            color: context.colorScheme.shadow.withValues(
                              alpha: shadowAlpha,
                            ),
                            blurRadius: 10 * frame.liftShadow,
                            offset: Offset(0, 5 * frame.liftShadow),
                          ),
                        ]
                      : null,
                ),
                child: ClipRSuperellipse(
                  borderRadius: AppRadius.all(_flagCorner),
                  child: CustomPaint(
                    foregroundPainter:
                        (frame.edgeGloss > 0.02 || frame.hoverGloss > 0.02)
                        ? _FlagGlossPainter(
                            edge: frame.edgeGloss,
                            sheenPosition: frame.sheenPos,
                            hover: frame.hoverGloss,
                          )
                        : null,
                    child: faceWidget,
                  ),
                ),
              );

              final transformed = Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: card,
              );
              return switch (widget.current) {
                _LoadedFlag(:final code) => Semantics(
                  label: code,
                  image: true,
                  child: transformed,
                ),
                _SignalCardFace() => ExcludeSemantics(child: transformed),
              };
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
