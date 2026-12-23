part of 'routing_map.dart';

class _RoutingGlobe extends StatefulWidget {
  const _RoutingGlobe({
    required this.land,
    required this.stops,
    required this.interactive,
    required this.horizon,
    required this.animate,
  });

  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final bool interactive;
  final bool horizon;
  final bool animate;

  @override
  State<_RoutingGlobe> createState() => _RoutingGlobeState();
}

enum _GlobeMotion { idle, recenter, inertia }

class _RoutingGlobeState extends State<_RoutingGlobe>
    with TickerProviderStateMixin {
  static const _recenterDuration = Duration(milliseconds: 520);
  static const _inertiaDuration = Duration(milliseconds: 700);
  static const _pulseDuration = Duration(milliseconds: 3400);
  static const _inertiaDamping = 4.6;
  static const _latLimit = 1.25;

  late final AnimationController _motionController = AnimationController(
    vsync: this,
    duration: _recenterDuration,
  )..addListener(_onMotionTick);

  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  );

  late final ValueNotifier<(double, double)> _view = ValueNotifier(_center());
  late final Listenable _repaint = Listenable.merge([_view, _pulseController]);

  _GlobeMotion _motion = _GlobeMotion.idle;
  (double, double) _motionStart = (0, 0);
  (double, double) _motionTarget = (0, 0);
  double _velLon = 0;
  double _velLat = 0;
  double _panDiameter = 200;

  bool get _hasRouteSegment {
    for (var i = 1; i < widget.stops.length; i++) {
      if (widget.stops[i - 1] != null && widget.stops[i] != null) return true;
    }
    return false;
  }

  (double, double) _center() {
    final points = widget.stops
        .map(
          (stop) => stop == null
              ? null
              : _SpherePoint.fromDegrees(stop.longitude, stop.latitude),
        )
        .toList();
    final known = points.nonNulls.toList();
    if (known.isEmpty) {
      return (105 * _radians, (widget.horizon ? -2 : 18) * _radians);
    }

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
      return _applyHorizonTilt(
        math.atan2(first.y, first.x),
        math.asin(first.z.clamp(-1.0, 1.0)),
      );
    }
    final longitude = math.atan2(y, x);
    final latitude = math.atan2(z, horizontal);
    if (known.length == 1) return _applyHorizonTilt(longitude, latitude);

    const tilt = 45 * _radians;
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
      if (showsRoute(focusLongitude, capped, minimumDepth: .24)) {
        return _applyHorizonTilt(focusLongitude, capped);
      }
    }
    final baseLat = showsRoute(longitude, capped) ? capped : latitude;
    return _applyHorizonTilt(longitude, baseLat);
  }

  (double, double) _applyHorizonTilt(double lon, double lat) {
    if (!widget.horizon) {
      return (_wrapAngle(lon), lat.clamp(-_latLimit, _latLimit));
    }
    var minLat = lat;
    for (final stop in widget.stops) {
      if (stop == null) continue;
      final stopLat = stop.latitude * _radians;
      if (stopLat < minLat) minLat = stopLat;
    }
    final domeLat = math.min(lat - 0.30, minLat - 0.18).clamp(-0.92, 0.85);
    return (_wrapAngle(lon), domeLat);
  }

  void _onMotionTick() {
    if (_motion == _GlobeMotion.recenter) {
      final t = Curves.easeOutCubic.transform(_motionController.value);
      final dLon = _wrapAngle(_motionTarget.$1 - _motionStart.$1);
      final dLat = _motionTarget.$2 - _motionStart.$2;
      _view.value = (
        _wrapAngle(_motionStart.$1 + dLon * t),
        (_motionStart.$2 + dLat * t).clamp(-_latLimit, _latLimit),
      );
    } else if (_motion == _GlobeMotion.inertia) {
      final elapsed =
          _motionController.value * _inertiaDuration.inMilliseconds / 1000;
      final factor =
          (1 - math.exp(-_inertiaDamping * elapsed)) / _inertiaDamping;
      _view.value = (
        _wrapAngle(_motionStart.$1 + _velLon * factor),
        (_motionStart.$2 + _velLat * factor).clamp(-_latLimit, _latLimit),
      );
    }
  }

  void _animateTo((double, double) target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _motionController.stop();
      _motion = _GlobeMotion.idle;
      _view.value = target;
      return;
    }
    _motion = _GlobeMotion.recenter;
    _motionStart = _view.value;
    _motionTarget = target;
    _motionController
      ..duration = _recenterDuration
      ..forward(from: 0);
  }

  void _syncPulse() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final shouldPulse = widget.animate && !reduced && _hasRouteSegment;
    if (shouldPulse) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
      return;
    }
    _pulseController.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _RoutingGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.stops, widget.stops) ||
        oldWidget.horizon != widget.horizon) {
      _animateTo(_center());
    }
    if (oldWidget.animate != widget.animate ||
        !listEquals(oldWidget.stops, widget.stops)) {
      _syncPulse();
    }
  }

  void _handlePanStart(DragStartDetails details) {
    _motionController.stop();
    _motion = _GlobeMotion.idle;
    _velLon = 0;
    _velLat = 0;
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    final scale = math.pi / math.max(120.0, _panDiameter);
    final current = _view.value;
    _view.value = (
      _wrapAngle(current.$1 - details.delta.dx * scale),
      (current.$2 + details.delta.dy * scale).clamp(-_latLimit, _latLimit),
    );
  }

  void _handlePanEnd(DragEndDetails details) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final velocity = details.velocity.pixelsPerSecond;
    final scale = math.pi / math.max(120.0, _panDiameter);
    final vLon = (-velocity.dx * scale).clamp(-8.0, 8.0);
    final vLat = (velocity.dy * scale).clamp(-6.0, 6.0);
    if (vLon.abs() + vLat.abs() < 0.12) return;
    _motion = _GlobeMotion.inertia;
    _motionStart = _view.value;
    _velLon = vLon;
    _velLat = vLat;
    _motionController
      ..duration = _inertiaDuration
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _motionController.dispose();
    _pulseController.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : constraints.maxHeight;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : width;
        _panDiameter = widget.horizon ? width : math.min(width, height);
        final globe = CustomPaint(
          size: Size(width, height),
          painter: _GlobePainter(
            land: widget.land,
            stops: widget.stops,
            colors: colors,
            view: _view,
            pulse: _pulseController,
            horizon: widget.horizon,
            animatePulse: widget.animate && !reduced && _hasRouteSegment,
            repaint: _repaint,
          ),
        );
        if (!widget.interactive) return globe;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: _handlePanStart,
          onPanUpdate: _handlePanUpdate,
          onPanEnd: _handlePanEnd,
          onDoubleTap: () => _animateTo(_center()),
          child: globe,
        );
      },
    );
  }
}
