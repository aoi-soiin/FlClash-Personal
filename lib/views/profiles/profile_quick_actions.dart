import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

part 'profile_quick_actions_overlay.dart';

const _touchDevices = {
  PointerDeviceKind.touch,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
};

const _longPressDelay = Duration(milliseconds: 320);
const _capsuleHeight = 52.0;
const _capsuleButtonSize = 44.0;
const _capsuleButtonGap = 4.0;
const _capsuleHorizontalPadding = 6.0;
const _capsuleGapFromCard = 10.0;
const _dividerWidth = 1.0;
const _dividerGap = 6.0;
const _capsuleEdgeMargin = 16.0;
const _maxBlurSigma = 8.0;
const _springTolerance = Tolerance(distance: 0.002, velocity: 0.01);

SpringDescription _swiftSpring(double response, double dampingFraction) {
  final omega = (2 * math.pi) / response;
  return SpringDescription(
    mass: 1,
    stiffness: omega * omega,
    damping: 2 * dampingFraction * omega,
  );
}

final _liftSpring = _swiftSpring(0.40, 0.82);
final _popSpring = _swiftSpring(0.36, 0.80);
final _settleSpring = _swiftSpring(0.42, 0.86);
final _tapSpring = _swiftSpring(0.24, 0.80);

class ProfileQuickActionRegion extends StatefulWidget {
  const ProfileQuickActionRegion({
    super.key,
    required this.menuBuilder,
    required this.previewBuilder,
    required this.child,
  });

  final List<PopupMenuItem> Function(BuildContext context)? menuBuilder;
  final WidgetBuilder previewBuilder;
  final Widget child;

  @override
  State<ProfileQuickActionRegion> createState() =>
      _ProfileQuickActionRegionState();
}

class _ProfileQuickActionRegionState extends State<ProfileQuickActionRegion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  int? _pointer;
  Offset? _downPosition;
  bool _lifted = false;
  _ProfileQuickActionRoute? _route;

  bool get _enabled => widget.menuBuilder != null;

  @override
  void didUpdateWidget(ProfileQuickActionRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) {
      _cancelPress();
      _closeRoute();
    }
  }

  @override
  void dispose() {
    _closeRoute();
    _press.dispose();
    super.dispose();
  }

  void _animatePress(bool down) {
    final target = down ? 1.0 : 0.0;
    if (context.disableAnimations) {
      _press.value = target;
      return;
    }
    _press.animateWith(
      SpringSimulation(
        _tapSpring,
        _press.value,
        target,
        _press.velocity,
        tolerance: _springTolerance,
      ),
    );
  }

  void _cancelPress() {
    _pointer = null;
    _downPosition = null;
    if (_press.value != 0 || _press.isAnimating) {
      _animatePress(false);
    }
  }

  void _closeRoute() {
    final route = _route;
    if (route == null) {
      return;
    }
    _route = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isCurrent) {
        route.navigator?.pop();
      }
    });
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_enabled ||
        _lifted ||
        !_touchDevices.contains(event.kind) ||
        _pointer != null) {
      return;
    }
    _pointer = event.pointer;
    _downPosition = event.position;
    _animatePress(true);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _downPosition == null) {
      return;
    }
    if ((event.position - _downPosition!).distance > kTouchSlop) {
      _cancelPress();
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer == _pointer) {
      _cancelPress();
    }
  }

  Future<void> _openPopover() async {
    if (!_enabled || _lifted || _route != null) {
      return;
    }
    final items = widget.menuBuilder?.call(context);
    final navigator = Navigator.maybeOf(context);
    final navigatorBox = navigator?.context.findRenderObject();
    final box = context.findRenderObject();
    if (items == null ||
        items.isEmpty ||
        navigator == null ||
        navigatorBox is! RenderBox ||
        box is! RenderBox ||
        !box.hasSize) {
      return;
    }
    final cardRect = MatrixUtils.transformRect(
      box.getTransformTo(navigatorBox),
      Offset.zero & box.size,
    );
    _cancelPress();
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _lifted = true);
    final route = _route = _ProfileQuickActionRoute(
      cardRect: cardRect,
      items: items,
      preview: widget.previewBuilder(context),
    );
    final chosen = await navigator.push(route);
    if (identical(_route, route)) {
      _route = null;
    }
    if (!mounted) {
      return;
    }
    setState(() => _lifted = false);
    chosen?.call();
  }

  @override
  Widget build(BuildContext context) {
    final content = Visibility(
      visible: !_lifted,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: AnimatedBuilder(
        animation: _press,
        child: widget.child,
        builder: (_, child) {
          final p = _press.value.clamp(0.0, 1.0);
          return Transform.scale(scale: 1.0 - 0.025 * p, child: child);
        },
      ),
    );
    return ContextMenuRegion(
      menuBuilder: widget.menuBuilder,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        child: RawGestureDetector(
          gestures: {
            if (_enabled)
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      debugOwner: this,
                      duration: _longPressDelay,
                      supportedDevices: _touchDevices,
                    ),
                    (recognizer) => recognizer.onLongPressStart = (_) {
                      unawaited(_openPopover());
                    },
                  ),
          },
          child: content,
        ),
      ),
    );
  }
}
