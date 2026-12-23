part of 'usage_summary.dart';

class _UsageRing extends StatefulWidget {
  const _UsageRing({
    required this.sum,
    required this.size,
    this.focus = UsageTrafficFocus.all,
  });

  final UsageSum sum;
  final double size;
  final UsageTrafficFocus focus;

  @override
  State<_UsageRing> createState() => _UsageRingState();
}

class _UsageRingState extends State<_UsageRing>
    with SingleTickerProviderStateMixin {
  static final _blendSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 576,
    ratio: 1,
  );

  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  late final UsageSpring _value = UsageSpring(_targetValue, clamp01: true);
  late final UsageSpring _emptyBlend = UsageSpring(_targetEmpty, clamp01: true);
  double _origin = 0;

  bool get _isEmpty => widget.sum.total == 0;
  int get _targetPercent => widget.focus == UsageTrafficFocus.direct
      ? widget.sum.directPercent
      : widget.sum.proxyPercent;
  double get _targetValue => _isEmpty ? 0 : _targetPercent / 100;
  double get _targetEmpty => _isEmpty ? 1 : 0;

  void _tick(Duration elapsed) {
    final t = _origin + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final done =
        _value.isDone(t, tolerance: 0.001) &&
        _emptyBlend.isDone(t, tolerance: 0.005);
    if (done) {
      _ticker.stop();
      _value.snap(_value.target, t);
      _emptyBlend.snap(_emptyBlend.target, t);
    }
    _time.value = t;
  }

  void _snap() {
    _ticker.stop();
    final t = _time.value;
    _value.snap(_targetValue, t);
    _emptyBlend.snap(_targetEmpty, t);
  }

  void _retarget() {
    final target = _targetValue;
    final targetEmpty = _targetEmpty;
    if ((_value.target - target).abs() <= 1e-6 &&
        (_emptyBlend.target - targetEmpty).abs() <= 1e-6) {
      return;
    }
    final t = _time.value;
    final delay = !_ticker.isActive
        ? usageRingStagger.inMicroseconds / Duration.microsecondsPerSecond
        : 0.0;
    _value.retarget(target, t, usageSpring, delay: delay);
    _emptyBlend.retarget(targetEmpty, t, _blendSpring, delay: delay);
    if (!_ticker.isActive) {
      _origin = t;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(_UsageRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sum == widget.sum && oldWidget.focus == widget.focus) return;
    if (context.disableAnimations) {
      _snap();
    } else {
      _retarget();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final colors = DashboardColors.of(context);
    final isDirect = widget.focus == UsageTrafficFocus.direct;
    final on = isDirect ? colors.series2 : context.colorScheme.primary;
    final unlit = widget.focus == UsageTrafficFocus.all
        ? colors.series2
        : colors.track;
    final emptyTarget = _isEmpty;
    final percent = _targetPercent;
    if (context.disableAnimations && _ticker.isActive) {
      _snap();
    }
    return Semantics(
      container: true,
      label: emptyTarget
          ? l.usageNoTraffic
          : isDirect
          ? l.usageDirectShare(percent)
          : l.usageProxyShare(percent),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: RepaintBoundary(
          child: ValueListenableBuilder<double>(
            valueListenable: _time,
            builder: (context, t, child) {
              final value = _value.valueAt(t).clamp(0.0, 1.0);
              final emptyMix = _emptyBlend.valueAt(t).clamp(0.0, 1.0);
              final off = Color.lerp(unlit, colors.track, emptyMix)!;
              return CustomPaint(
                painter: PercentRingPainter(
                  value: value,
                  strokeScale: 1.12,
                  on: on,
                  off: off,
                ),
                child: child,
              );
            },
            child: Padding(
              padding: EdgeInsets.all(widget.size * 0.22),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RollingFigure(
                      value: percent,
                      label: emptyTarget ? '—' : '$percent%',
                      style: AppTextStyle.headline
                          .of(context, emphasized: true)
                          .toTabular,
                    ),
                    if (!emptyTarget)
                      Text(
                        isDirect ? l.direct : l.usageProxy,
                        style: AppTextStyle.caption2
                            .of(context)
                            .copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
