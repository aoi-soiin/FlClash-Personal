import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

part 'routing_globe.dart';
part 'routing_globe_painter.dart';

(Color, Color, Color) routingGlobeStopColors(ColorScheme colors) {
  final dark = colors.brightness == Brightness.dark;
  final origin = dark ? const Color(0xff2dd4a0) : const Color(0xff0d9488);
  final via = colors.primary;
  final target = Color.lerp(
    colors.primary,
    dark ? const Color(0xffffffff) : const Color(0xff000000),
    dark ? 0.28 : 0.12,
  )!;
  return (origin, via, target);
}

class RouteMapPoint {
  const RouteMapPoint(this.longitude, this.latitude);
  final double longitude;
  final double latitude;

  @override
  bool operator ==(Object other) =>
      other is RouteMapPoint &&
      other.longitude == longitude &&
      other.latitude == latitude;

  @override
  int get hashCode => Object.hash(longitude, latitude);
}

class RoutingMap extends StatelessWidget {
  const RoutingMap({
    super.key,
    required this.land,
    required this.stops,
    this.height = 134,
    this.globe = false,
    this.interactiveGlobe = false,
    this.horizonGlobe = false,
    this.animate = true,
  });

  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final double height;
  final bool globe;
  final bool interactiveGlobe;
  final bool horizonGlobe;
  final bool animate;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: globe
          ? _RoutingGlobe(
              land: land,
              stops: stops,
              interactive: interactiveGlobe,
              horizon: horizonGlobe,
              animate: animate,
            )
          : CustomPaint(
              painter: _MapPainter(land, stops, Theme.of(context).colorScheme),
            ),
    ),
  );
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.land, this.stops, this.colors);
  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final ColorScheme colors;

  Offset _project(double longitude, double latitude, Size size) => Offset(
    (longitude % 360) / 360 * size.width,
    (80 - latitude) / 140 * size.height,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final landPaint = Paint()..color = colors.onSurface.withValues(alpha: 0.12);
    for (final polygon in land) {
      if (polygon.isEmpty) continue;
      final path = Path();
      var previous = polygon.first.dx % 360;
      for (var i = 0; i < polygon.length; i++) {
        var longitude = polygon[i].dx % 360;
        while (longitude - previous > 180) {
          longitude -= 360;
        }
        while (longitude - previous < -180) {
          longitude += 360;
        }
        previous = longitude;
        final x = longitude / 360 * size.width;
        final y = (80 - polygon[i].dy) / 140 * size.height;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      for (final shift in [-size.width, 0.0, size.width]) {
        canvas.save();
        canvas.translate(shift, 0);
        canvas.drawPath(path, landPaint);
        canvas.restore();
      }
    }
    final grid = Paint()
      ..color = colors.onSurface.withValues(alpha: 0.035)
      ..strokeWidth = 0.5;
    for (var i = 1; i < 6; i++) {
      canvas.drawLine(
        Offset(size.width * i / 6, 0),
        Offset(size.width * i / 6, size.height),
        grid,
      );
    }
    final positions = [
      for (final stop in stops)
        stop == null ? null : _project(stop.longitude, stop.latitude, size),
    ];
    for (var i = 1; i < positions.length; i++) {
      final from = positions[i - 1];
      final to = positions[i];
      if (from == null || to == null) continue;
      final lift = math.max(14.0, (to.dx - from.dx).abs() * 0.34);
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(
          from.dx + (to.dx - from.dx) * 0.25,
          from.dy - lift,
          to.dx - (to.dx - from.dx) * 0.25,
          to.dy - lift,
          to.dx,
          to.dy,
        );
      final color = i == 1 ? const Color(0xff34d399) : const Color(0xff38bdf8);
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    for (var i = 0; i < positions.length; i++) {
      if (positions[i] == null) continue;
      final color = i == 0 ? const Color(0xff34d399) : const Color(0xff38bdf8);
      canvas.drawCircle(
        positions[i]!,
        7,
        Paint()..color = color.withValues(alpha: 0.12),
      );
      canvas.drawCircle(positions[i]!, 3, Paint()..color = color);
      canvas.drawCircle(positions[i]!, 1.2, Paint()..color = colors.surface);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter oldDelegate) =>
      oldDelegate.land != land ||
      !listEquals(oldDelegate.stops, stops) ||
      oldDelegate.colors != colors;
}
