import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart'
    show SpringDescription, SpringSimulation, Tolerance;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/liquid_glass.dart' show LiquidGlassFade;

final _dockHideSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 420),
);
final _dockRevealSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 320),
  bounce: 0.24,
);
const _chromeTolerance = Tolerance(distance: 0.006, velocity: 0.05);

class ScrollChromeController extends ValueNotifier<bool> {
  ScrollChromeController() : super(true);
  double _travel = 0;
  bool _dragging = false;

  void show() {
    _travel = 0;
    _dragging = false;
    value = true;
  }

  bool handleScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final metrics = notification.metrics;
    if (metrics.pixels <= metrics.minScrollExtent + 2 ||
        metrics.maxScrollExtent <= metrics.minScrollExtent) {
      show();
      return false;
    }
    if (notification is ScrollStartNotification) {
      _dragging = notification.dragDetails != null;
      _travel = 0;
    } else if (notification is ScrollUpdateNotification &&
        (_dragging || notification.dragDetails != null)) {
      final delta = notification.scrollDelta ?? 0;
      if (delta == 0) return false;
      if (_travel.sign != delta.sign) _travel = 0;
      _travel += delta;
      if (_travel >= 24) value = false;
      if (_travel <= -10) value = true;
    } else if (notification is ScrollEndNotification) {
      _dragging = false;
      _travel = 0;
    }
    return false;
  }
}

class ScrollChromeScope extends InheritedWidget {
  const ScrollChromeScope({
    super.key,
    required this.controller,
    required super.child,
  });
  final ScrollChromeController controller;

  static ScrollChromeController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ScrollChromeScope>()
      ?.controller;

  @override
  bool updateShouldNotify(ScrollChromeScope oldWidget) =>
      oldWidget.controller != controller;
}

class ScrollChromeTransition extends StatefulWidget {
  const ScrollChromeTransition({
    super.key,
    required this.controller,
    required this.offset,
    this.forceVisible = false,
    this.shrink = false,
    required this.child,
  });
  final ScrollChromeController controller;
  final Offset offset;
  final bool forceVisible;
  final bool shrink;
  final Widget child;

  @override
  State<ScrollChromeTransition> createState() => _ScrollChromeTransitionState();
}

typedef _ChromePose = ({double scale, double departure, double opacity});

class _ScrollChromeTransitionState extends State<ScrollChromeTransition>
    with SingleTickerProviderStateMixin {
  late bool _shown = widget.controller.value || widget.forceVisible;
  late _ChromePose _from = _shown
      ? (scale: 1.0, departure: 0.0, opacity: 1.0)
      : (scale: 0.80, departure: 1.0, opacity: 0.0);
  // Runs 0 -> 1 for the active transition from [_from] toward [_shown].
  late final AnimationController _step = AnimationController.unbounded(
    vsync: this,
    value: 1.0,
  );
  late final _ChromeOpacityAnimation _opacity = _ChromeOpacityAnimation(
    parent: _step,
    opacityOf: () => _pose().opacity,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncShown);
  }

  @override
  void didUpdateWidget(covariant ScrollChromeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncShown);
      widget.controller.addListener(_syncShown);
    }
    _syncShown();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncShown);
    _step.dispose();
    super.dispose();
  }

  _ChromePose _pose() {
    final raw = _step.value;
    final p = raw.clamp(0.0, 1.0);
    if (!_shown) {
      final contraction = Curves.easeOutCubic.transform(p);
      final departureT = _hideDeparture(p);
      final scale = lerpDouble(_from.scale, 0.80, contraction)!;
      final departure = lerpDouble(_from.departure, 1.0, departureT)!;
      final opacity = lerpDouble(_from.opacity, 0.0, departureT)!;
      return (scale: scale, departure: departure, opacity: opacity);
    }
    final remaining = 1 - p;
    final overshoot = (raw - 1.0).clamp(0.0, 0.14);
    final scale =
        lerpDouble(_from.scale, 1.0, p)! + (1 - _from.scale) * overshoot * 1.45;
    final departure =
        _from.departure * Curves.easeOutCubic.transform(remaining) -
        overshoot * 0.45;
    final opacity = lerpDouble(_from.opacity, 1.0, (p / 0.68).clamp(0.0, 1.0))!;
    return (scale: scale, departure: departure, opacity: opacity);
  }

  void _syncShown() {
    final next = widget.controller.value || widget.forceVisible;
    if (next == _shown) {
      return;
    }
    if (widget.shrink) {
      _from = _pose();
    }
    setState(() => _shown = next);
    if (!widget.shrink) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _step.value = 1.0;
      return;
    }
    _step.value = 0.0;
    _step.animateWith(
      SpringSimulation(
        next ? _dockRevealSpring : _dockHideSpring,
        0.0,
        1.0,
        0.0,
        tolerance: _chromeTolerance,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (widget.shrink) {
      return IgnorePointer(
        ignoring: !shown,
        child: ExcludeSemantics(
          excluding: !shown,
          child: AnimatedBuilder(
            animation: _step,
            child: widget.child,
            builder: (_, child) {
              final pose = _pose();
              return FractionalTranslation(
                translation: widget.offset * pose.departure,
                child: Transform.scale(
                  scale: pose.scale,
                  alignment: Alignment.bottomCenter,
                  child: LiquidGlassFade(
                    opacity: _opacity,
                    child: TickerMode(
                      enabled: pose.opacity > 0.005,
                      child: child!,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: AnimatedSlide(
          offset: shown ? Offset.zero : widget.offset,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: duration,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

double _hideDeparture(double p) =>
    Curves.easeInCubic.transform(((p - 0.42) / 0.58).clamp(0.0, 1.0));

class _ChromeOpacityAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ChromeOpacityAnimation({required this.parent, required this.opacityOf});

  @override
  final Animation<double> parent;
  final double Function() opacityOf;

  @override
  double get value => opacityOf();
}
