import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class ViewportVisibility extends StatefulWidget {
  const ViewportVisibility({
    super.key,
    required this.onChanged,
    required this.child,
  });
  final ValueChanged<bool> onChanged;
  final Widget child;

  @override
  State<ViewportVisibility> createState() => _ViewportVisibilityState();
}

class _ViewportVisibilityState extends State<ViewportVisibility>
    with WidgetsBindingObserver {
  ScrollPosition? _position;
  bool? _visible;
  var _scheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (_position != position) {
      _position?.removeListener(_scheduleCheck);
      _position = position;
      _position?.addListener(_scheduleCheck);
    }
    _scheduleCheck();
  }

  @override
  void didChangeMetrics() => _scheduleCheck();

  void _scheduleCheck() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return;
      final viewport = RenderAbstractViewport.maybeOf(box);
      final visible =
          viewport == null ||
          MatrixUtils.transformRect(
            box.getTransformTo(viewport),
            box.paintBounds,
          ).overlaps(viewport.paintBounds);
      if (_visible == visible) return;
      _visible = visible;
      widget.onChanged(visible);
    });
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleCheck);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _scheduleCheck();
          return false;
        },
        child: SizeChangedLayoutNotifier(
          child: LayoutBuilder(
            builder: (_, _) {
              _scheduleCheck();
              return widget.child;
            },
          ),
        ),
      );
}
