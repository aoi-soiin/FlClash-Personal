part of 'routing_map.dart';

class _RoutingGlobe extends StatefulWidget {
  const _RoutingGlobe({
    required this.land,
    required this.stops,
    required this.interactive,
  });

  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final bool interactive;

  @override
  State<_RoutingGlobe> createState() => _RoutingGlobeState();
}

class _RoutingGlobeState extends State<_RoutingGlobe> {
  late (double, double) _view = _center();

  (double, double) _center() {
    final points = widget.stops
        .map(
          (stop) => stop == null
              ? null
              : _SpherePoint.fromDegrees(stop.longitude, stop.latitude),
        )
        .toList();
    final known = points.nonNulls.toList();
    if (known.isEmpty) return (105 * _radians, 18 * _radians);

    var x = 0.0;
    var y = 0.0;
    var z = 0.0;
    for (final point in known) {
      x += point.x;
      y += point.y;
      z += point.z;
    }
    final horizontal = math.sqrt(x * x + y * y);
    if (horizontal * horizontal + z * z < 1e-10) {
      final first = known.first;
      return (math.atan2(first.y, first.x), math.asin(first.z));
    }
    final longitude = math.atan2(y, x);
    final latitude = math.atan2(z, horizontal);
    if (known.length == 1) return (longitude, latitude);

    const tilt = 47 * _radians;
    bool showsRoute(double lon, double lat, {double minimumDepth = .025}) {
      final front = _SpherePoint.fromRadians(lon, lat);
      return known.every((point) => point.dot(front) >= minimumDepth);
    }

    final capped = latitude.clamp(-tilt, tilt);
    final node = points.skip(1).take(points.length - 2).nonNulls.firstOrNull;
    if (node != null) {
      const nodeWeight = .36;
      final focusLongitude = math.atan2(
        y + node.y * nodeWeight,
        x + node.x * nodeWeight,
      );
      if (showsRoute(focusLongitude, capped, minimumDepth: .27)) {
        return (focusLongitude, capped);
      }
    }
    return (longitude, showsRoute(longitude, capped) ? capped : latitude);
  }

  @override
  void didUpdateWidget(covariant _RoutingGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.stops, widget.stops)) _view = _center();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final diameter = math.min(constraints.maxWidth, constraints.maxHeight);
      final globe = CustomPaint(
        size: Size.square(diameter),
        painter: _GlobePainter(
          widget.land,
          widget.stops,
          Theme.of(context).colorScheme,
          _view,
        ),
      );
      return Center(
        child: widget.interactive
            ? GestureDetector(
                onPanUpdate: (details) => setState(() {
                  final scale = math.pi / diameter;
                  _view = (
                    (_view.$1 - details.delta.dx * scale) % (2 * math.pi),
                    (_view.$2 + details.delta.dy * scale).clamp(
                      -math.pi / 2,
                      math.pi / 2,
                    ),
                  );
                }),
                child: globe,
              )
            : globe,
      );
    },
  );
}

const _radians = math.pi / 180;
const _originColor = Color(0xff34d399);
const _targetColor = Color(0xff38bdf8);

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
    return _SpherePoint(x / length, y / length, z / length);
  }
}

final _coastlines = Expando<List<List<_SpherePoint>>>();
final _graticule = <List<_SpherePoint>>[
  for (var latitude = -45; latitude <= 45; latitude += 45)
    [
      for (var longitude = -180; longitude <= 180; longitude += 5)
        _SpherePoint.fromDegrees(longitude.toDouble(), latitude.toDouble()),
    ],
  for (var longitude = 0; longitude < 360; longitude += 45)
    [
      for (var latitude = -90; latitude <= 90; latitude += 5)
        _SpherePoint.fromDegrees(longitude.toDouble(), latitude.toDouble()),
    ],
];

class _GlobePainter extends CustomPainter {
  _GlobePainter(this.land, this.stops, this.colors, this.view);

  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final ColorScheme colors;
  final (double, double) view;

  late final _sinLon = math.sin(view.$1);
  late final _cosLon = math.cos(view.$1);
  late final _sinLat = math.sin(view.$2);
  late final _cosLat = math.cos(view.$2);

  (Offset, double) _project(_SpherePoint point, Offset center, double radius) {
    final forward = point.x * _cosLon + point.y * _sinLon;
    return (
      center +
          Offset(
            (point.y * _cosLon - point.x * _sinLon) * radius,
            (forward * _sinLat - point.z * _cosLat) * radius,
          ),
      forward * _cosLat + point.z * _sinLat,
    );
  }

  Path _path(Iterable<_SpherePoint> points, Offset center, double radius) {
    final path = Path();
    (Offset, double)? previous;
    for (final point in points) {
      final here = _project(point, center, radius);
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
          // Close the cut along the horizon rather than across the ocean.
          final sweep = (angle - exit + 3 * math.pi) % (2 * math.pi) - math.pi;
          path.arcTo(bounds, exit, sweep, false);
        }
      }
      if (next.$2 >= 0) path.lineTo(next.$1.dx, next.$1.dy);
      previous = next;
    }
    path.close();
  }

  Iterable<_SpherePoint> _arc(_SpherePoint from, _SpherePoint to) sync* {
    final dot = from.dot(to).clamp(-1.0, 1.0);
    final angle = math.acos(dot);
    if (angle < 1e-5) return;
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
    for (var i = 0; i <= 32; i++) {
      final phase = angle * i / 32;
      final a = math.cos(phase);
      final b = math.sin(phase);
      yield _SpherePoint(
        a * from.x + b * perpendicular.x,
        a * from.y + b * perpendicular.y,
        a * from.z + b * perpendicular.z,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2 - 2;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final bounds = Rect.fromCircle(center: center, radius: radius);
    Color neutral(Color color) =>
        HSLColor.fromColor(color).withSaturation(0).toColor();
    final surface = neutral(colors.surface);
    final contrast = neutral(colors.onSurface);
    final dark = colors.brightness == Brightness.dark;
    final ocean = RadialGradient(
      center: const Alignment(-.32, -.36),
      radius: .85,
      colors: [
        Color.alphaBlend(contrast.withValues(alpha: dark ? .08 : .02), surface),
        Color.alphaBlend(
          contrast.withValues(alpha: dark ? .015 : .09),
          surface,
        ),
      ],
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = ocean.createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(bounds));
    final coasts = _coastlines[land] ??= [
      for (final polygon in land)
        if (polygon.length >= 3)
          [
            for (final point in polygon)
              _SpherePoint.fromDegrees(point.dx, point.dy),
          ],
    ];
    final landShape = Path();
    for (final coast in coasts) {
      _addLand(landShape, coast, center, radius, bounds);
    }
    canvas.drawPath(
      landShape,
      Paint()..color = contrast.withValues(alpha: .20),
    );
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5
      ..color = contrast.withValues(alpha: .065);
    for (final line in _graticule) {
      canvas.drawPath(_path(line, center, radius), gridPaint);
    }
    final points = [
      for (final stop in stops)
        if (stop == null)
          null
        else
          _SpherePoint.fromDegrees(stop.longitude, stop.latitude),
    ];
    final routePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;
    for (var i = 1; i < points.length; i++) {
      final from = points[i - 1];
      final to = points[i];
      if (from == null || to == null) continue;
      routePaint.color = i == 1 ? _originColor : _targetColor;
      canvas.drawPath(_path(_arc(from, to), center, radius), routePaint);
    }
    for (final (index, point) in points.indexed) {
      if (point == null) continue;
      final (position, depth) = _project(point, center, radius);
      if (depth < 0) continue;
      final color = index == 0 ? _originColor : _targetColor;
      canvas.drawCircle(
        position,
        6,
        Paint()..color = color.withValues(alpha: .25),
      );
      canvas.drawCircle(position, 2.7, Paint()..color = color);
    }
    canvas.restore();
    canvas.drawCircle(
      center,
      radius,
      gridPaint..color = contrast.withValues(alpha: .12),
    );
  }

  @override
  bool shouldRepaint(_GlobePainter oldDelegate) =>
      oldDelegate.land != land ||
      !listEquals(oldDelegate.stops, stops) ||
      oldDelegate.colors != colors ||
      oldDelegate.view != view;
}
