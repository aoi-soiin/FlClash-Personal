import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class PercentRingPainter extends CustomPainter {
  const PercentRingPainter({
    required this.value,
    required this.on,
    required this.off,
    this.strokeScale = 1,
  });

  static const _count = 60;

  final double value;
  final Color on;
  final Color off;
  final double strokeScale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final scale = size.shortestSide / 132;
    final outer = size.shortestSide / 2 - 4 * scale;
    final lit = (value.clamp(0.0, 1.0) * _count).round();
    final paint = Paint()
      ..strokeWidth = 2.4 * scale * strokeScale
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _count; i++) {
      final angle = i / _count * math.pi * 2 - math.pi / 2;
      final inner = outer - (i % 5 == 0 ? 13 : 8) * scale;
      final direction = Offset(math.cos(angle), math.sin(angle));
      paint.color = i < lit ? on : off;
      canvas.drawLine(
        center + direction * outer,
        center + direction * inner,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(PercentRingPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.on != on ||
      oldDelegate.off != off ||
      oldDelegate.strokeScale != strokeScale;
}

class PercentArcPainter extends CustomPainter {
  const PercentArcPainter({
    required this.value,
    required this.empty,
    required this.on,
    required this.off,
    required this.wash,
    required this.textDirection,
  });

  static const _ticks = 34;

  final double value;
  final bool empty;
  final Color on;
  final Color off;
  final Color wash;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rtl = textDirection == TextDirection.rtl;
    if (rtl) {
      canvas
        ..save()
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final center = Offset(size.width * 0.985, -size.height * 0.23);
    final radius = math.min(size.width * 0.53, size.height * 1.04);
    const startAngle = math.pi * 0.94;
    const endAngle = math.pi * 0.50;

    final washPath = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: math.max(0, radius - 11)),
        endAngle,
        startAngle - endAngle,
        false,
      )
      ..close();
    canvas.drawPath(washPath, Paint()..color = wash);

    final clamped = value.clamp(0.0, 1.0);
    final lit = empty
        ? 0
        : math.max(clamped > 0 ? 1 : 0, (clamped * _ticks).round());
    final paint = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < _ticks; i++) {
      final frac = i / (_ticks - 1);
      final angle = startAngle - frac * (startAngle - endAngle);
      final len = i % 5 == 0 ? 13.0 : 8.0;
      final dir = Offset(math.cos(angle), math.sin(angle));
      paint.color = i < lit ? on : off;
      canvas.drawLine(
        center + dir * radius,
        center + dir * (radius - len),
        paint,
      );
    }

    if (rtl) {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PercentArcPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.empty != empty ||
      oldDelegate.on != on ||
      oldDelegate.off != off ||
      oldDelegate.wash != wash ||
      oldDelegate.textDirection != textDirection;
}
