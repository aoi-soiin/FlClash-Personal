import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

class OutboundGhostScan extends StatefulWidget {
  const OutboundGhostScan({
    super.key,
    required this.active,
    this.dim = false,
    required this.child,
  });

  final bool active;
  final bool dim;
  final Widget child;

  @override
  State<OutboundGhostScan> createState() => _OutboundGhostScanState();
}

class _OutboundGhostScanState extends State<OutboundGhostScan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(OutboundGhostScan oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _sync();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !reduced) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
      return;
    }
    _controller.stop();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      return Opacity(opacity: widget.dim ? 0.56 : 0.72, child: widget.child);
    }
    final colorScheme = context.colorScheme;
    final baseColor = colorScheme.onSurface.withValues(alpha: 0.36);
    final highlightColor = colorScheme.primary;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          if (widget.dim) {
            final wave = 0.5 - 0.5 * math.cos(_controller.value * 2 * math.pi);
            return Opacity(opacity: 0.48 + 0.18 * wave, child: child);
          }
          final center = -0.35 + _controller.value * 1.70;
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [baseColor, highlightColor, baseColor],
              stops: [
                (center - 0.24).clamp(0.0, 1.0),
                center.clamp(0.0, 1.0),
                (center + 0.24).clamp(0.0, 1.0),
              ],
            ).createShader(bounds),
            child: child,
          );
        },
      ),
    );
  }
}

class OutboundSignalDots extends StatefulWidget {
  const OutboundSignalDots({
    super.key,
    required this.height,
    this.segmented = true,
  });

  final double height;
  final bool segmented;

  @override
  State<OutboundSignalDots> createState() => _OutboundSignalDotsState();
}

class _OutboundSignalDotsState extends State<OutboundSignalDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colorScheme = context.colorScheme;
    final width = widget.segmented ? 124.0 : 48.0;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          width: width,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (_, _) => CustomPaint(
              painter: _SignalDotsPainter(
                progress: _controller.value,
                segmented: widget.segmented,
                reduced: reduced,
                primary: colorScheme.primary,
                muted: colorScheme.onSurface.withValues(alpha: 0.22),
                separator: colorScheme.onSurface.withValues(alpha: 0.28),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignalDotsPainter extends CustomPainter {
  const _SignalDotsPainter({
    required this.progress,
    required this.segmented,
    required this.reduced,
    required this.primary,
    required this.muted,
    required this.separator,
  });

  final double progress;
  final bool segmented;
  final bool reduced;
  final Color primary;
  final Color muted;
  final Color separator;

  static const _ipv4Groups = [3, 2, 3, 2];

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final paint = Paint()..style = PaintingStyle.fill;
    if (!segmented) {
      const count = 6;
      const baseRadius = 2.1;
      const step = 7.4;
      for (var i = 0; i < count; i++) {
        final s = _dotPulse(i, 0.085);
        paint.color = Color.lerp(muted, primary, s)!;
        canvas.drawCircle(
          Offset(baseRadius + 1 + i * step, cy),
          baseRadius * (0.76 + 0.38 * s),
          paint,
        );
      }
      return;
    }
    const baseRadius = 2.4;
    const dotStep = 7.2;
    const sepGap = 8.0;
    var x = baseRadius + 1;
    var dotIndex = 0;
    for (var g = 0; g < _ipv4Groups.length; g++) {
      final count = _ipv4Groups[g];
      for (var i = 0; i < count; i++) {
        final s = _dotPulse(dotIndex, 0.068);
        paint.color = Color.lerp(muted, primary, s)!;
        canvas.drawCircle(Offset(x, cy), baseRadius * (0.76 + 0.40 * s), paint);
        dotIndex++;
        if (i < count - 1) {
          x += dotStep;
        }
      }
      if (g < _ipv4Groups.length - 1) {
        x += sepGap;
        paint.color = separator;
        canvas.drawCircle(Offset(x, cy + 2.2), 1.25, paint);
        x += sepGap;
      }
    }
  }

  double _dotPulse(int index, double phaseStep) {
    if (reduced) return 0.32;
    final phase = (progress - index * phaseStep) % 1.0;
    final raw = 0.5 - 0.5 * math.cos(phase * 2 * math.pi);
    return math.pow(raw, 1.6).toDouble();
  }

  @override
  bool shouldRepaint(_SignalDotsPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.segmented != segmented ||
      oldDelegate.reduced != reduced ||
      oldDelegate.primary != primary ||
      oldDelegate.muted != muted ||
      oldDelegate.separator != separator;
}

class OutboundProbingChips extends StatefulWidget {
  const OutboundProbingChips({super.key, required this.height});

  final double height;

  @override
  State<OutboundProbingChips> createState() => _OutboundProbingChipsState();
}

class _OutboundProbingChipsState extends State<OutboundProbingChips>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _pill({
    required double width,
    required Color fill,
    required Color border,
    required int dotCount,
    required int phaseStart,
    required bool reduced,
    required Color primary,
    required Color muted,
  }) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: AppShape.full.copyWith(
          side: BorderSide(color: border, width: 0.85),
        ),
      ),
      child: SizedBox(
        width: width,
        height: widget.height,
        child: CustomPaint(
          painter: _ChipDotsPainter(
            progress: _controller.value,
            dotCount: dotCount,
            phaseStart: phaseStart,
            reduced: reduced,
            primary: primary,
            muted: muted,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colorScheme = context.colorScheme;
    final primary = colorScheme.primary;
    final muted = colorScheme.onSurface.withValues(alpha: 0.22);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, _) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              _pill(
                width: 48,
                fill: primary.withValues(alpha: 0.07),
                border: primary.withValues(alpha: 0.24),
                dotCount: 2,
                phaseStart: 0,
                reduced: reduced,
                primary: primary,
                muted: muted,
              ),
              _pill(
                width: 36,
                fill: primary.withValues(alpha: 0.045),
                border: primary.withValues(alpha: 0.18),
                dotCount: 1,
                phaseStart: 2,
                reduced: reduced,
                primary: primary,
                muted: muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipDotsPainter extends CustomPainter {
  const _ChipDotsPainter({
    required this.progress,
    required this.dotCount,
    required this.phaseStart,
    required this.reduced,
    required this.primary,
    required this.muted,
  });

  final double progress;
  final int dotCount;
  final int phaseStart;
  final bool reduced;
  final Color primary;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    const baseRadius = 2.1;
    const step = 7.6;
    final cy = size.height / 2;
    final span = (dotCount - 1) * step;
    final startX = (size.width - span) / 2;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < dotCount; i++) {
      final double s;
      if (reduced) {
        s = 0.40;
      } else {
        final phase = (progress - (phaseStart + i) * 0.11) % 1.0;
        final raw = 0.5 - 0.5 * math.cos(phase * 2 * math.pi);
        s = math.pow(raw, 1.6).toDouble();
      }
      paint.color = Color.lerp(muted, primary, s)!;
      canvas.drawCircle(
        Offset(startX + i * step, cy),
        baseRadius * (0.76 + 0.38 * s),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ChipDotsPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.dotCount != dotCount ||
      oldDelegate.phaseStart != phaseStart ||
      oldDelegate.reduced != reduced ||
      oldDelegate.primary != primary ||
      oldDelegate.muted != muted;
}
