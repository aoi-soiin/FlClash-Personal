import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';

const double _visibleRatio = 0.004;

class TrafficWaveChart extends StatefulWidget {
  const TrafficWaveChart({
    super.key,
    required this.upload,
    required this.download,
    required this.revision,
    this.capacity = 30,
    this.active = true,
    this.fadeColor,
  });
  final List<double> upload;
  final List<double> download;
  final int? revision;
  final int capacity;
  final bool active;
  final Color? fadeColor;

  @override
  State<TrafficWaveChart> createState() => _TrafficWaveChartState();
}

class _TrafficWaveChartState extends State<TrafficWaveChart>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  var _rawUp = <double>[];
  var _rawDown = <double>[];
  var _up = <double>[];
  var _down = <double>[];
  double _from = 0;
  double _to = 0;
  double _upScale = 8192;
  double _downScale = 8192;
  double _nextUpScale = 8192;
  double _nextDownScale = 8192;
  bool _reduceMotion = false;
  bool _ticking = true;
  bool _foreground = true;
  bool _settleNextSample = false;

  bool get _canAnimate =>
      !_reduceMotion && _ticking && _foreground && widget.active;

  double get _position => _from + (_to - _from) * _motion.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _reset();
  }

  void _reset() {
    _rawUp = _pad(widget.upload);
    _rawDown = _pad(widget.download);
    _up = _smooth(_rawUp);
    _down = _smooth(_rawDown);
    _from = _to = 0;
    _upScale = _nextUpScale = _peak(_up);
    _downScale = _nextDownScale = _peak(_down);
    _motion.value = 1;
  }

  List<double> _pad(List<double> values) {
    final length = widget.capacity + 6;
    final count = math.min(values.length, length);
    return List.filled(length - count, 0.0, growable: true)
      ..addAll(values.skip(values.length - count));
  }

  static List<double> _smooth(List<double> values) {
    const weights = [1.0, 4.0, 6.0, 4.0, 1.0];
    final result = List<double>.filled(values.length, 0);
    for (var i = 0; i < values.length; i++) {
      var sum = 0.0;
      for (var j = 0; j < weights.length; j++) {
        final index = i - 4 + j;
        if (index >= 0) {
          final sample = values[index];
          if (sample > 0) {
            sum += sample * weights[j];
          }
        }
      }
      result[i] = sum / 16;
    }
    return result;
  }

  static double _peak(List<double> values) =>
      values.fold<double>(8192, math.max);

  bool _hasVisibleWave(List<double> values, double scale, double nextScale) {
    final threshold = math.min(scale, nextScale) * _visibleRatio;
    final start = math.max(0, values.length - widget.capacity - 3);
    for (var i = start; i < values.length; i++) {
      if (values[i] >= threshold) {
        return true;
      }
    }
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _ticking = TickerMode.valuesOf(context).enabled;
    if (!_canAnimate) _motion.value = 1;
  }

  @override
  void didUpdateWidget(TrafficWaveChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(widget.upload, oldWidget.upload) &&
        listEquals(widget.download, oldWidget.download) &&
        widget.revision == oldWidget.revision) {
      if (!_canAnimate) _motion.value = 1;
      return;
    }
    final added = widget.revision != null && oldWidget.revision != null
        ? widget.revision! - oldWidget.revision!
        : 1;
    if (widget.capacity != oldWidget.capacity ||
        added <= 0 ||
        added > widget.upload.length ||
        widget.upload.isEmpty) {
      _reset();
      return;
    }
    final position = _position;
    final blend = _motion.value;
    _upScale += (_nextUpScale - _upScale) * blend;
    _downScale += (_nextDownScale - _downScale) * blend;
    final oldUp = _rawUp.skip(math.max(0, _rawUp.length - widget.capacity - 6));
    final oldDown = _rawDown.skip(
      math.max(0, _rawDown.length - widget.capacity - 6),
    );
    _rawUp = [...oldUp, ...widget.upload.skip(widget.upload.length - added)];
    _rawDown = [
      ...oldDown,
      ...widget.download.skip(widget.download.length - added),
    ];
    _up = _smooth(_rawUp);
    _down = _smooth(_rawDown);
    _from = (position - _to).clamp(-1, 0);
    _to = added.toDouble();
    _nextUpScale = math.max(_upScale * 0.97, _peak(_up));
    _nextDownScale = math.max(_downScale * 0.97, _peak(_down));
    final settle = _settleNextSample;
    _settleNextSample = false;
    final visible =
        _hasVisibleWave(_up, _upScale, _nextUpScale) ||
        _hasVisibleWave(_down, _downScale, _nextDownScale);
    if (!_canAnimate || settle || !visible) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _foreground = state == AppLifecycleState.resumed;
      if (!_foreground) _settleNextSample = true;
      _motion.value = 1;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (_, _) => CustomPaint(
      painter: _WavePainter(
        up: _up,
        down: _down,
        capacity: widget.capacity,
        position: _position,
        upScale: _upScale + (_nextUpScale - _upScale) * _motion.value,
        downScale: _downScale + (_nextDownScale - _downScale) * _motion.value,
        pending: _to,
        fadeColor: widget.fadeColor,
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.up,
    required this.down,
    required this.capacity,
    required this.position,
    required this.upScale,
    required this.downScale,
    required this.pending,
    this.fadeColor,
  });
  final List<double> up;
  final List<double> down;
  final int capacity;
  final double position;
  final double upScale;
  final double downScale;
  final double pending;
  final Color? fadeColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final dark = fadeColor == null || fadeColor!.computeLuminance() < 0.5;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _draw(canvas, size, up, upScale, const Color(0xff34d399), .81, dark: dark);
    _draw(
      canvas,
      size,
      down,
      downScale,
      const Color(0xff38bdf8),
      .86,
      dark: dark,
    );
    if (fadeColor case final fade?) {
      _paintEdgeFade(canvas, size, fade);
    }
    canvas.restore();
  }

  void _draw(
    Canvas canvas,
    Size size,
    List<double> values,
    double scale,
    Color color,
    double baseline, {
    required bool dark,
  }) {
    final threshold = scale * _visibleRatio;
    if (!values.any((value) => value >= threshold)) return;
    final step = size.width / (capacity - 1);
    final path = Path();
    final firstX = size.width - (values.length - 1 - pending + position) * step;
    double y(int i) =>
        size.height *
        (baseline -
            (baseline - 1 / 3) *
                (values[i.clamp(0, values.length - 1)] / scale).clamp(0, 1));
    path.moveTo(firstX, y(0));
    for (var i = 1; i < values.length; i++) {
      final x = firstX + (i - 1) * step;
      final left = ((y(i) - y(i - 2)) / 2).clamp(
        -size.height / 6,
        size.height / 6,
      );
      final right = ((y(i + 1) - y(i - 1)) / 2).clamp(
        -size.height / 6,
        size.height / 6,
      );
      path.cubicTo(
        x + step / 3,
        y(i - 1) + left / 3,
        x + step * 2 / 3,
        y(i) - right / 3,
        x + step,
        y(i),
      );
    }
    final lastX = firstX + (values.length - 1) * step;
    final area = Path.from(path)
      ..lineTo(lastX, size.height)
      ..lineTo(firstX, size.height)
      ..close();
    final areaTop = size.height / 3;
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: dark ? 0.14 : 0.10),
            color.withValues(alpha: dark ? 0.03 : 0.02),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.72, 1],
        ).createShader(Rect.fromLTRB(0, areaTop, size.width, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: dark ? 0.52 : 0.58),
    );
  }

  void _paintEdgeFade(Canvas canvas, Size size, Color fade) {
    final edge = math.min(24.0, size.width * 0.08);
    if (edge <= 0) {
      return;
    }
    final transparent = fade.withValues(alpha: 0);
    final leftRect = Rect.fromLTWH(0, 0, edge, size.height);
    canvas.drawRect(
      leftRect,
      Paint()
        ..shader = LinearGradient(
          colors: [fade, transparent],
        ).createShader(leftRect),
    );
    final rightRect = Rect.fromLTWH(size.width - edge, 0, edge, size.height);
    canvas.drawRect(
      rightRect,
      Paint()
        ..shader = LinearGradient(
          colors: [transparent, fade],
        ).createShader(rightRect),
    );
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      up != oldDelegate.up ||
      down != oldDelegate.down ||
      position != oldDelegate.position ||
      upScale != oldDelegate.upScale ||
      downScale != oldDelegate.downScale ||
      fadeColor != oldDelegate.fadeColor;
}
