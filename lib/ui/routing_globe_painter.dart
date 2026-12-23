part of 'routing_map.dart';

const _radians = math.pi / 180;

double _wrapAngle(double angle) =>
    ((angle + math.pi) % (2 * math.pi)) - math.pi;

class _SpherePoint {
  const _SpherePoint(this.x, this.y, this.z);

  factory _SpherePoint.fromDegrees(double longitude, double latitude) {
    return _SpherePoint.fromRadians(longitude * _radians, latitude * _radians);
  }

  factory _SpherePoint.fromRadians(double lon, double lat) {
    final cosLat = math.cos(lat);
    return _SpherePoint(
      math.cos(lon) * cosLat,
      math.sin(lon) * cosLat,
      math.sin(lat),
    );
  }

  final double x;
  final double y;
  final double z;

  double dot(_SpherePoint b) => x * b.x + y * b.y + z * b.z;

  _SpherePoint normalized() {
    final length = math.sqrt(dot(this));
    if (length < 1e-9) return this;
    return _SpherePoint(x / length, y / length, z / length);
  }
}

class _GlobeGeometryCache {
  _GlobeGeometryCache(this.coasts, this.dots);

  final List<List<_SpherePoint>> coasts;
  final Float32List dots;
}

final _geometryCache = Expando<_GlobeGeometryCache>();

_GlobeGeometryCache _cacheFor(List<List<Offset>> land) {
  return _geometryCache[land] ??= _GlobeGeometryCache([
    for (final polygon in land)
      if (polygon.length >= 3)
        [
          for (final point in polygon)
            _SpherePoint.fromDegrees(point.dx, point.dy),
        ],
  ], _sampleLandDots(land));
}

Float32List _sampleLandDots(List<List<Offset>> land) {
  if (land.isEmpty) return Float32List(0);
  final packed = <double>[];
  final crossings = <double>[];
  var ring = 0;
  for (var lat = -60.0; lat <= 78.0; lat += 1.8) {
    crossings.clear();
    for (final polygon in land) {
      final n = polygon.length;
      if (n < 3) continue;
      for (var i = 0, j = n - 1; i < n; j = i++) {
        final a = polygon[j];
        final b = polygon[i];
        if ((a.dx - b.dx).abs() > 180) continue;
        if ((a.dy > lat) != (b.dy > lat)) {
          crossings.add(a.dx + (lat - a.dy) * (b.dx - a.dx) / (b.dy - a.dy));
        }
      }
    }
    if (crossings.length < 2) {
      ring++;
      continue;
    }
    crossings.sort();
    final latRad = lat * _radians;
    final cosLat = math.cos(latRad);
    final sinLat = math.sin(latRad);
    final count = math.max(8, (180 * cosLat).round());
    final step = 360.0 / count;
    final offset = ring.isOdd ? step * 0.5 : 0.0;
    var cursor = 0;
    for (var idx = 0; idx < count; idx++) {
      final lon = -180.0 + idx * step + offset;
      while (cursor < crossings.length && crossings[cursor] < lon) {
        cursor++;
      }
      if (cursor.isOdd) {
        final leftDist = lon - crossings[cursor - 1];
        final rightDist = cursor < crossings.length
            ? crossings[cursor] - lon
            : 360.0;
        final coastDist = math.min(leftDist, rightDist) * cosLat;
        final lonRad = lon * _radians;
        packed
          ..add(math.cos(lonRad) * cosLat)
          ..add(math.sin(lonRad) * cosLat)
          ..add(sinLat)
          ..add(coastDist < 2.6 ? 1.0 : 0.0);
      }
    }
    ring++;
  }
  return Float32List.fromList(packed);
}

final _graticule = <(List<_SpherePoint>, bool)>[
  for (var latitude = -60; latitude <= 60; latitude += 30)
    (
      [
        for (var longitude = -180; longitude <= 180; longitude += 5)
          _SpherePoint.fromDegrees(longitude.toDouble(), latitude.toDouble()),
      ],
      latitude == 0,
    ),
  for (var longitude = 0; longitude < 360; longitude += 30)
    (
      [
        for (var latitude = -85; latitude <= 85; latitude += 5)
          _SpherePoint.fromDegrees(longitude.toDouble(), latitude.toDouble()),
      ],
      false,
    ),
];

class _GlobePainter extends CustomPainter {
  _GlobePainter({
    required this.land,
    required this.stops,
    required this.colors,
    required this.view,
    required this.pulse,
    required this.horizon,
    required this.animatePulse,
    super.repaint,
  });

  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final ColorScheme colors;
  final ValueNotifier<(double, double)> view;
  final Animation<double> pulse;
  final bool horizon;
  final bool animatePulse;

  late double _sinLon;
  late double _cosLon;
  late double _sinLat;
  late double _cosLat;

  (Offset, double) _project(
    _SpherePoint point,
    Offset center,
    double radius, {
    double altitude = 1.0,
  }) {
    final forward = point.x * _cosLon + point.y * _sinLon;
    final scale = radius * altitude;
    return (
      center +
          Offset(
            (point.y * _cosLon - point.x * _sinLon) * scale,
            (forward * _sinLat - point.z * _cosLat) * scale,
          ),
      forward * _cosLat + point.z * _sinLat,
    );
  }

  Path _visibleLine(
    List<_SpherePoint> points,
    Offset center,
    double radius, {
    bool closed = false,
  }) {
    final path = Path();
    (Offset, double)? previous;
    final count = closed ? points.length + 1 : points.length;
    for (var i = 0; i < count; i++) {
      final here = _project(points[i % points.length], center, radius);
      if (previous == null) {
        if (here.$2 >= 0) path.moveTo(here.$1.dx, here.$1.dy);
      } else if ((previous.$2 >= 0) != (here.$2 >= 0)) {
        final edge = Offset.lerp(
          previous.$1,
          here.$1,
          previous.$2 / (previous.$2 - here.$2),
        )!;
        if (here.$2 >= 0) {
          path.moveTo(edge.dx, edge.dy);
          path.lineTo(here.$1.dx, here.$1.dy);
        } else {
          path.lineTo(edge.dx, edge.dy);
        }
      } else if (here.$2 >= 0) {
        path.lineTo(here.$1.dx, here.$1.dy);
      }
      previous = here;
    }
    return path;
  }

  void _addLand(
    Path path,
    List<_SpherePoint> coast,
    Offset center,
    double radius,
    Rect bounds,
  ) {
    var start = 0;
    var first = _project(coast.first, center, radius);
    while (first.$2 < 0) {
      if (++start == coast.length) return;
      first = _project(coast[start], center, radius);
    }
    var previous = first;
    path.moveTo(first.$1.dx, first.$1.dy);
    double? exit;
    for (var step = 1; step <= coast.length; step++) {
      final next = step == coast.length
          ? first
          : _project(coast[(start + step) % coast.length], center, radius);
      if ((previous.$2 >= 0) != (next.$2 >= 0)) {
        final crossing =
            Offset.lerp(
              previous.$1,
              next.$1,
              previous.$2 / (previous.$2 - next.$2),
            )! -
            center;
        final angle = crossing.direction;
        if (next.$2 < 0) {
          exit = angle;
          final edge = center + Offset.fromDirection(angle, radius);
          path.lineTo(edge.dx, edge.dy);
        } else if (exit != null) {
          final sweep = (angle - exit + 3 * math.pi) % (2 * math.pi) - math.pi;
          path.arcTo(bounds, exit, sweep, false);
          exit = null;
        }
      }
      if (next.$2 >= 0) path.lineTo(next.$1.dx, next.$1.dy);
      previous = next;
    }
    path.close();
  }

  List<(_SpherePoint, double)> _elevatedArc(
    _SpherePoint from,
    _SpherePoint to,
  ) {
    final dot = from.dot(to).clamp(-1.0, 1.0);
    final angle = math.acos(dot);
    if (angle < 1e-5) return const [];
    final lift = math.min(0.28, 0.09 + 0.19 * (angle / math.pi));
    final perpendicular = math.pi - angle < 1e-6
        ? (from.z.abs() < .9
                  ? _SpherePoint(-from.y, from.x, 0)
                  : _SpherePoint(0, -from.z, from.y))
              .normalized()
        : _SpherePoint(
            to.x - dot * from.x,
            to.y - dot * from.y,
            to.z - dot * from.z,
          ).normalized();
    const steps = 44;
    return [
      for (var i = 0; i <= steps; i++)
        () {
          final t = i / steps;
          final phase = angle * t;
          final a = math.cos(phase);
          final b = math.sin(phase);
          return (
            _SpherePoint(
              a * from.x + b * perpendicular.x,
              a * from.y + b * perpendicular.y,
              a * from.z + b * perpendicular.z,
            ),
            1.0 + lift * math.sin(math.pi * t),
          );
        }(),
    ];
  }

  void _paintSphereBase(
    Canvas canvas,
    Offset center,
    double radius,
    Rect bounds,
    bool dark,
  ) {
    final primary = colors.primary;
    final atmoRect = Rect.fromCircle(center: center, radius: radius * 1.24);
    canvas.drawCircle(
      center,
      radius * 1.24,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primary.withValues(alpha: dark ? 0.22 : 0.13),
            primary.withValues(alpha: dark ? 0.06 : 0.035),
            primary.withValues(alpha: 0),
          ],
          stops: const [0.71, 0.87, 1.0],
        ).createShader(atmoRect),
    );

    if (!horizon) {
      canvas.save();
      canvas.translate(center.dx, center.dy + radius + 5);
      canvas.scale(1, 0.22);
      final shadowR = radius * 0.72;
      canvas.drawCircle(
        Offset.zero,
        shadowR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color(dark ? 0x6b000000 : 0x220f172a),
              const Color(0x00000000),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: shadowR)),
      );
      canvas.restore();
    }

    final ocean = RadialGradient(
      center: const Alignment(-0.34, -0.38),
      radius: 1.05,
      colors: dark
          ? [
              Color.lerp(const Color(0xff262a34), primary, 0.08)!,
              const Color(0xff171920),
              const Color(0xff0c0d12),
            ]
          : [
              const Color(0xffffffff),
              Color.lerp(const Color(0xffedf0f5), primary, 0.04)!,
              Color.lerp(const Color(0xffd5dbe4), primary, 0.06)!,
            ],
      stops: const [0.0, 0.56, 1.0],
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = ocean.createShader(bounds),
    );
  }

  void _paintLandHybrid(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    Rect bounds,
    bool dark,
  ) {
    final cache = _cacheFor(land);
    final primary = colors.primary;

    final gridPaint = Paint()..style = PaintingStyle.stroke;
    for (final (line, isEquator) in _graticule) {
      gridPaint
        ..strokeWidth = isEquator ? 0.75 : 0.45
        ..color = (dark ? const Color(0xffffffff) : const Color(0xff0f172a))
            .withValues(
              alpha: dark
                  ? (isEquator ? 0.09 : 0.04)
                  : (isEquator ? 0.08 : 0.035),
            );
      canvas.drawPath(_visibleLine(line, center, radius), gridPaint);
    }

    final landShape = Path();
    for (final coast in cache.coasts) {
      _addLand(landShape, coast, center, radius, bounds);
    }
    final landFill = RadialGradient(
      center: const Alignment(-0.34, -0.38),
      radius: 1.08,
      colors: dark
          ? [
              Color.lerp(
                const Color(0xffaab4c6),
                primary,
                0.14,
              )!.withValues(alpha: 0.18),
              const Color(0xff647087).withValues(alpha: 0.08),
            ]
          : [
              Color.lerp(
                const Color(0xff2d3a4e),
                primary,
                0.12,
              )!.withValues(alpha: 0.13),
              const Color(0xff2d3a4e).withValues(alpha: 0.17),
            ],
    );
    canvas.drawPath(landShape, Paint()..shader = landFill.createShader(bounds));

    final coastStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..strokeJoin = StrokeJoin.round
      ..color = dark
          ? const Color(0xffffffff).withValues(alpha: 0.20)
          : const Color(0xff0f172a).withValues(alpha: 0.16);
    for (final coast in cache.coasts) {
      canvas.drawPath(
        _visibleLine(coast, center, radius, closed: true),
        coastStroke,
      );
    }

    _paintMicroDots(canvas, size, center, radius, cache.dots, dark);

    final rim = RadialGradient(
      colors: [
        const Color(0x00000000),
        primary.withValues(alpha: dark ? 0.08 : 0.05),
        primary.withValues(alpha: dark ? 0.34 : 0.24),
      ],
      stops: const [0.72, 0.84, 1.0],
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = rim.createShader(bounds),
    );
  }

  void _paintMicroDots(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    Float32List dots,
    bool dark,
  ) {
    if (dots.isEmpty) return;
    final soft = <double>[];
    final crisp = <double>[];
    final maxY = size.height + 4;
    final maxX = size.width + 4;
    for (var i = 0; i < dots.length; i += 4) {
      final px = dots[i];
      final py = dots[i + 1];
      final pz = dots[i + 2];
      final forward = px * _cosLon + py * _sinLon;
      final depth = forward * _cosLat + pz * _sinLat;
      if (depth < 0) continue;
      final sx = center.dx + (py * _cosLon - px * _sinLon) * radius;
      final sy = center.dy + (forward * _sinLat - pz * _cosLat) * radius;
      if (sy < -4 || sy > maxY || sx < -4 || sx > maxX) continue;
      if (depth > 0.54 || dots[i + 3] > 0.5) {
        crisp
          ..add(sx)
          ..add(sy);
      } else {
        soft
          ..add(sx)
          ..add(sy);
      }
    }
    if (soft.isNotEmpty) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.fromList(soft),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.35
          ..color = dark
              ? const Color(0xffc3cddf).withValues(alpha: 0.28)
              : const Color(0xff37445a).withValues(alpha: 0.22),
      );
    }
    if (crisp.isNotEmpty) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.fromList(crisp),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.75
          ..color = dark
              ? const Color(0xffebf0fa).withValues(alpha: 0.58)
              : const Color(0xff202c40).withValues(alpha: 0.48),
      );
    }
  }

  void _paintArcsAndNodes(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    bool dark,
  ) {
    final (originColor, viaColor, targetColor) = routingGlobeStopColors(colors);
    final points = [
      for (final stop in stops)
        stop == null
            ? null
            : _SpherePoint.fromDegrees(stop.longitude, stop.latitude),
    ];

    final validSegments = <int>[];
    for (var i = 1; i < points.length; i++) {
      if (points[i - 1] != null && points[i] != null) validSegments.add(i);
    }

    final pulseVal = animatePulse ? pulse.value : -1.0;
    for (var segIndex = 0; segIndex < validSegments.length; segIndex++) {
      final i = validSegments[segIndex];
      final arc = _elevatedArc(points[i - 1]!, points[i]!);
      if (arc.isEmpty) continue;
      final colorA = i == 1 ? originColor : viaColor;
      final colorB = i == points.length - 1 ? targetColor : viaColor;

      double? segPhase;
      if (pulseVal >= 0) {
        final span = validSegments.length == 1 ? 0.72 : 0.44;
        final start = validSegments.length == 1 ? 0.0 : segIndex * 0.40;
        if (pulseVal >= start && pulseVal <= start + span) {
          segPhase = (pulseVal - start) / span;
        }
      }
      _drawSingleArc(
        canvas,
        arc,
        center,
        radius,
        colorA,
        colorB,
        dark,
        segPhase,
      );
    }

    final breath = animatePulse
        ? 0.5 + 0.5 * math.sin(pulse.value * 4 * math.pi)
        : 0.35;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      if (point == null) continue;
      final (pos, depth) = _project(point, center, radius);
      if (depth < -0.02 || pos.dy > size.height + 4) continue;
      final color = i == 0
          ? originColor
          : (i == points.length - 1 ? targetColor : viaColor);
      final isRelay = i > 0 && i < points.length - 1;
      final haloR = (isRelay ? 8.5 : 7.0) + breath * 2.2;
      canvas.drawCircle(
        pos,
        haloR,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.52), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: pos, radius: haloR)),
      );
      canvas.drawCircle(pos, isRelay ? 3.5 : 3.0, Paint()..color = color);
      canvas.drawCircle(pos, 1.3, Paint()..color = const Color(0xffffffff));
    }
  }

  void _drawSingleArc(
    Canvas canvas,
    List<(_SpherePoint, double)> arc,
    Offset center,
    double radius,
    Color colorA,
    Color colorB,
    bool dark,
    double? phase,
  ) {
    final projected = <(Offset, bool)>[];
    Offset? firstVisible;
    Offset? lastVisible;
    for (final (pt, alt) in arc) {
      final (pos, depth) = _project(pt, center, radius, altitude: alt);
      final visible = depth >= -0.02 || (pos - center).distance >= radius - 0.5;
      projected.add((pos, visible));
      if (visible) {
        firstVisible ??= pos;
        lastVisible = pos;
      }
    }
    if (firstVisible == null || lastVisible == null) return;

    final path = Path();
    var drawing = false;
    for (final (pos, visible) in projected) {
      if (visible) {
        if (!drawing) {
          path.moveTo(pos.dx, pos.dy);
          drawing = true;
        } else {
          path.lineTo(pos.dx, pos.dy);
        }
      } else {
        drawing = false;
      }
    }

    final spanRect = Rect.fromPoints(firstVisible, lastVisible).inflate(1);
    final alignmentA = Alignment(
      firstVisible.dx <= lastVisible.dx ? -1 : 1,
      firstVisible.dy <= lastVisible.dy ? -1 : 1,
    );
    final alignmentB = Alignment(-alignmentA.x, -alignmentA.y);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 6.5
        ..shader = LinearGradient(
          begin: alignmentA,
          end: alignmentB,
          colors: [
            colorA.withValues(alpha: dark ? 0.24 : 0.16),
            colorB.withValues(alpha: dark ? 0.30 : 0.20),
          ],
        ).createShader(spanRect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.0
        ..shader = LinearGradient(
          begin: alignmentA,
          end: alignmentB,
          colors: [
            colorA.withValues(alpha: 0.94),
            colorB.withValues(alpha: 0.98),
          ],
        ).createShader(spanRect),
    );

    if (phase != null) {
      _drawArcComet(canvas, projected, colorA, colorB, phase);
    }
  }

  void _drawArcComet(
    Canvas canvas,
    List<(Offset, bool)> projected,
    Color colorA,
    Color colorB,
    double phase,
  ) {
    final headIndex = (phase * (projected.length - 1)).floor().clamp(
      0,
      projected.length - 1,
    );
    final (headPos, headVisible) = projected[headIndex];
    if (!headVisible) return;
    final cometColor = phase < 0.5 ? colorA : colorB;
    final tailPath = Path();
    var tailOn = false;
    for (var k = math.max(0, headIndex - 6); k <= headIndex; k++) {
      final (p, vis) = projected[k];
      if (!vis) continue;
      if (!tailOn) {
        tailPath.moveTo(p.dx, p.dy);
        tailOn = true;
      } else {
        tailPath.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      tailPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.7
        ..color = cometColor.withValues(alpha: 0.95),
    );
    canvas.drawCircle(
      headPos,
      7.0,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xffffffff),
            cometColor.withValues(alpha: 0.85),
            cometColor.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.4, 1.0],
        ).createShader(Rect.fromCircle(center: headPos, radius: 7.0)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final current = view.value;
    _sinLon = math.sin(current.$1);
    _cosLon = math.cos(current.$1);
    _sinLat = math.sin(current.$2);
    _cosLat = math.cos(current.$2);

    final radius = horizon
        ? math.min(size.width * 0.56, size.height * 1.08)
        : size.shortestSide / 2 - 12;
    if (radius <= 0) return;
    final center = horizon
        ? Offset(size.width / 2, size.height * 1.14)
        : Offset(size.width / 2, size.height / 2 - 2);
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final dark = colors.brightness == Brightness.dark;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintSphereBase(canvas, center, radius, bounds, dark);

    canvas.save();
    canvas.clipPath(Path()..addOval(bounds));
    _paintLandHybrid(canvas, size, center, radius, bounds, dark);
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = colors.primary.withValues(alpha: dark ? 0.38 : 0.28),
    );

    _paintArcsAndNodes(canvas, size, center, radius, dark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlobePainter oldDelegate) =>
      oldDelegate.land != land ||
      !listEquals(oldDelegate.stops, stops) ||
      oldDelegate.colors != colors ||
      oldDelegate.horizon != horizon ||
      oldDelegate.animatePulse != animatePulse;
}
