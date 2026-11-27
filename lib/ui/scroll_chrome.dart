import 'package:flutter/widgets.dart';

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

class ScrollChromeTransition extends StatelessWidget {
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
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: controller,
    builder: (context, visible, child) {
      final shown = visible || forceVisible;
      final duration = MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240);
      if (shrink) {
        return IgnorePointer(
          ignoring: !shown,
          child: ExcludeSemantics(
            excluding: !shown,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: shown ? 0 : 1),
              duration: duration == Duration.zero
                  ? Duration.zero
                  : const Duration(milliseconds: 360),
              builder: (_, progress, child) {
                final contraction = Curves.easeOutCubic.transform(
                  (progress / .65).clamp(0, 1),
                );
                final departure = Curves.easeInCubic.transform(
                  ((progress - .25) / .75).clamp(0, 1),
                );
                return FractionalTranslation(
                  translation: offset * departure,
                  child: Transform.scale(
                    scale: 1 - .22 * contraction,
                    alignment: Alignment.bottomCenter,
                    child: Opacity(opacity: 1 - departure, child: child),
                  ),
                );
              },
              child: child,
            ),
          ),
        );
      }
      return IgnorePointer(
        ignoring: !shown,
        child: ExcludeSemantics(
          excluding: !shown,
          child: AnimatedSlide(
            offset: shown ? Offset.zero : offset,
            duration: duration,
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: shown ? 1 : 0,
              duration: duration,
              child: child,
            ),
          ),
        ),
      );
    },
    child: child,
  );
}
