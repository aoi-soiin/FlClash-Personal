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

  static const _majorTick = 13.0;
  static const _minorTick = 8.0;
  static const _washInset = _majorTick + 2.0;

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
    final radius = math.min(size.height * (202 / 196), size.width * 0.56);
    final center = Offset(
      size.width + radius * (10 / 202),
      -radius * (32 / 202),
    );
    canvas.drawCircle(
      center,
      math.max(0.0, radius - _washInset),
      Paint()..color = wash,
    );

    final startAngle =
        math.pi - math.asin((-center.dy / radius).clamp(0.0, 1.0));
    final endAngle = math.acos(
      ((size.width - center.dx) / radius).clamp(-1.0, 1.0),
    );
    final span = math.max(0.05, startAngle - endAngle);
    final ticks = (radius * span / 7.0).round().clamp(14, 60);
    final padAngle = math.min(0.03, 4 / radius);
    final firstAngle = startAngle - padAngle;
    final lastAngle = endAngle + padAngle;

    final clamped = value.clamp(0.0, 1.0);
    final lit = empty
        ? 0
        : math.max(clamped > 0 ? 1 : 0, (clamped * ticks).round());
    final paint = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < ticks; i++) {
      final frac = ticks > 1 ? i / (ticks - 1) : 0.0;
      final angle = firstAngle - frac * (firstAngle - lastAngle);
      final len = i % 5 == 0 ? _majorTick : _minorTick;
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
