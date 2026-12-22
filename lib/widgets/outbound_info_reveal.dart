import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

enum OutboundRevealStyle { wave, chip }

class OutboundInfoReveal extends StatefulWidget {
  const OutboundInfoReveal({
    super.key,
    required this.identity,
    this.enabled = true,
    this.delay = Duration.zero,
    this.style = OutboundRevealStyle.wave,
    required this.child,
  });

  final Object identity;
  final bool enabled;
  final Duration delay;
  final OutboundRevealStyle style;
  final Widget child;

  @override
  State<OutboundInfoReveal> createState() => _OutboundInfoRevealState();
}

class _OutboundInfoRevealState extends State<OutboundInfoReveal>
    with SingleTickerProviderStateMixin {
  static const _waveDuration = Duration(milliseconds: 340);
  static const _chipDuration = Duration(milliseconds: 290);
  static const _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _totalDuration,
  );
  Duration _activeDelay = Duration.zero;
  var _reduced = false;
  var _initialized = false;

  Duration get _motionDuration => switch (widget.style) {
    OutboundRevealStyle.wave => _waveDuration,
    OutboundRevealStyle.chip => _chipDuration,
  };

  Duration get _totalDuration => _activeDelay + _motionDuration;

  bool get _bypass => !widget.enabled || _reduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    final changed = reduced != _reduced;
    _reduced = reduced;
    if (!_initialized) {
      _initialized = true;
      _play();
    } else if (changed && _bypass) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(OutboundInfoReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identity != widget.identity) {
      _play();
    } else if (oldWidget.enabled != widget.enabled && _bypass) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _play() {
    _activeDelay = widget.delay;
    if (_bypass) {
      _controller.stop();
      _controller.value = 1;
      return;
    }
    _controller.duration = _totalDuration;
    _controller.forward(from: 0);
  }

  double get _localProgress {
    final totalUs = _totalDuration.inMicroseconds;
    if (totalUs <= 0) return 1;
    final delayFrac = _activeDelay.inMicroseconds / totalUs;
    final raw = _controller.value;
    if (raw <= delayFrac) return 0;
    return ((raw - delayFrac) / (1 - delayFrac)).clamp(0.0, 1.0);
  }

  double _opacityFor(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return switch (widget.style) {
      OutboundRevealStyle.wave => (_curve.transform(t) * 1.15).clamp(0.0, 1.0),
      OutboundRevealStyle.chip => (t / 0.65).clamp(0.0, 1.0),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_bypass) return widget.child;
    final textDirection = Directionality.of(context);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _localProgress;
        return Opacity(
          opacity: _opacityFor(t),
          alwaysIncludeSemantics: true,
          child: _OutboundRevealPaint(
            progress: t,
            style: widget.style,
            textDirection: textDirection,
            child: child,
          ),
        );
      },
    );
  }
}

class _OutboundRevealPaint extends SingleChildRenderObjectWidget {
  const _OutboundRevealPaint({
    required this.progress,
    required this.style,
    required this.textDirection,
    super.child,
  });

  final double progress;
  final OutboundRevealStyle style;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOutboundRevealPaint(
        progress: progress,
        style: style,
        textDirection: textDirection,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOutboundRevealPaint renderObject,
  ) {
    renderObject
      ..progress = progress
      ..style = style
      ..textDirection = textDirection;
  }
}

class _RenderOutboundRevealPaint extends RenderProxyBox {
  _RenderOutboundRevealPaint({
    required double progress,
    required OutboundRevealStyle style,
    required TextDirection textDirection,
  }) : _progress = progress,
       _style = style,
       _textDirection = textDirection;

  static const _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  double _progress;
  set progress(double value) {
    if (_progress == value) return;
    final wasActive = _progress > 0 && _progress < 1;
    final isActive = value > 0 && value < 1;
    _progress = value;
    if (wasActive != isActive) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  OutboundRevealStyle _style;
  set style(OutboundRevealStyle value) {
    if (_style == value) return;
    _style = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  final LayerHandle<TransformLayer> _transformLayer =
      LayerHandle<TransformLayer>();
  final LayerHandle<ShaderMaskLayer> _shaderLayer =
      LayerHandle<ShaderMaskLayer>();

  @override
  bool get alwaysNeedsCompositing =>
      child != null &&
      _style == OutboundRevealStyle.wave &&
      _progress > 0 &&
      _progress < 1;

  @override
  void dispose() {
    _transformLayer.layer = null;
    _shaderLayer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_progress <= 0 || _progress >= 1 || size.isEmpty) {
      _transformLayer.layer = null;
      _shaderLayer.layer = null;
      context.paintChild(child, offset);
      return;
    }
    final eased = _curve.transform(_progress);
    final ltr = _textDirection != TextDirection.rtl;
    final dx = (ltr ? -7.0 : 7.0) * (1 - eased);
    final matrix = Matrix4.identity()..translateByDouble(dx, 0.0, 0.0, 1.0);
    if (_style == OutboundRevealStyle.chip) {
      final scale = _progress < 0.72
          ? 0.90 + 0.13 * (_progress / 0.72)
          : 1.03 - 0.03 * ((_progress - 0.72) / 0.28);
      final cx = size.width / 2;
      final cy = size.height / 2;
      matrix
        ..translateByDouble(cx, cy, 0.0, 1.0)
        ..scaleByDouble(scale, scale, 1.0, 1.0)
        ..translateByDouble(-cx, -cy, 0.0, 1.0);
      _shaderLayer.layer = null;
      _transformLayer.layer = context.pushTransform(
        needsCompositing,
        offset,
        matrix,
        (context, offset) => context.paintChild(child, offset),
        oldLayer: _transformLayer.layer,
      );
      return;
    }
    final head = -0.22 + 1.22 * eased;
    final solid = head.clamp(0.0, 1.0);
    final fade = (head + 0.22).clamp(0.0, 1.0);
    final bounds = Offset.zero & size;
    final shader = LinearGradient(
      begin: ltr ? Alignment.centerLeft : Alignment.centerRight,
      end: ltr ? Alignment.centerRight : Alignment.centerLeft,
      colors: const [Colors.black, Colors.black, Colors.transparent],
      stops: [0.0, solid, fade],
    ).createShader(bounds);
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      matrix,
      (context, offset) {
        final layer = (_shaderLayer.layer ?? ShaderMaskLayer())
          ..shader = shader
          ..maskRect = offset & size
          ..blendMode = BlendMode.dstIn;
        _shaderLayer.layer = layer;
        context.pushLayer(
          layer,
          (context, offset) => context.paintChild(child, offset),
          offset,
        );
      },
      oldLayer: _transformLayer.layer,
    );
  }
}
