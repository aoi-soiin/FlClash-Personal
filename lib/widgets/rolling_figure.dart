import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'rolling_figure_motion.dart';

export 'rolling_figure_motion.dart'
    show RollingFigureCadence, RollingSlotSnapshot;

class RollingFigure extends StatefulWidget {
  const RollingFigure({
    super.key,
    this.value = 0,
    required this.label,
    required this.style,
    this.unitStyle,
    this.cadence = RollingFigureCadence.relaxed,
    this.enabled = true,
  });

  final int value;
  final String label;
  final TextStyle style;
  final TextStyle? unitStyle;
  final RollingFigureCadence cadence;
  final bool enabled;

  @visibleForTesting
  static List<RollingSlotSnapshot> debugSample({
    required String from,
    required String to,
    required double elapsedMs,
    RollingFigureCadence cadence = RollingFigureCadence.relaxed,
  }) {
    final plan = RollingFigurePlan.build(from, to, cadence: cadence);
    return [
      for (var i = 0; i < plan.slots.length; i++) plan.evaluate(i, elapsedMs),
    ];
  }

  @override
  State<RollingFigure> createState() => _RollingFigureState();
}

const _atlasGutter = 2.0;

class _RollingFigureState extends State<RollingFigure>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: widget.cadence.duration,
    value: 1,
  );
  String _previous = '';
  RollingFigurePlan _plan = RollingFigurePlan.empty;
  int _transitionId = 0;

  @override
  void initState() {
    super.initState();
    _motion.addStatusListener(_handleStatus);
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _plan = RollingFigurePlan.empty);
    }
  }

  static bool _isPlaceholder(String text) => text.isEmpty || text == '—';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && _motion.isAnimating) {
      _previous = widget.label;
      _plan = RollingFigurePlan.empty;
      _motion.value = 1;
    }
  }

  @override
  void didUpdateWidget(RollingFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cadence != oldWidget.cadence) {
      _motion.duration = widget.cadence.duration;
    }
    if (!widget.enabled ||
        MediaQuery.disableAnimationsOf(context) ||
        ModalRoute.of(context)?.isCurrent == false) {
      _previous = widget.label;
      _plan = RollingFigurePlan.empty;
      _motion.value = 1;
      return;
    }
    if (widget.label == oldWidget.label) return;
    if (_isPlaceholder(oldWidget.label) || _isPlaceholder(widget.label)) {
      _previous = widget.label;
      _plan = RollingFigurePlan.empty;
      _motion.value = 1;
      return;
    }
    if (_motion.value >= 0.25) _previous = oldWidget.label;
    if (_previous == widget.label) {
      _plan = RollingFigurePlan.empty;
      _motion.value = 1;
      return;
    }
    _plan = RollingFigurePlan.build(
      _previous,
      widget.label,
      cadence: widget.cadence,
    );
    _transitionId++;
    _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _motion
      ..removeStatusListener(_handleStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unitStyle = widget.unitStyle;
    final Widget staticText;
    if (unitStyle == null) {
      staticText = Text(widget.label, style: widget.style, maxLines: 1);
    } else {
      final (number, unit) = splitRollingLabel(widget.label);
      staticText = Text.rich(
        TextSpan(
          text: number,
          style: widget.style,
          children: [
            if (unit.isNotEmpty) TextSpan(text: unit, style: unitStyle),
          ],
        ),
        maxLines: 1,
      );
    }
    if (!widget.enabled ||
        MediaQuery.disableAnimationsOf(context) ||
        _motion.isCompleted ||
        _previous == widget.label ||
        _plan.slots.isEmpty) {
      return staticText;
    }
    final baseStyle = DefaultTextStyle.of(context).style;
    return RepaintBoundary(
      child: Semantics(
        label: widget.label,
        excludeSemantics: true,
        child: _RollingCanvas(
          animation: _motion,
          config: (
            plan: _plan,
            transitionId: _transitionId,
            numberStyle: baseStyle.merge(widget.style),
            unitStyle: baseStyle.merge(widget.unitStyle ?? widget.style),
            textScaler: MediaQuery.textScalerOf(context),
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
    );
  }
}

typedef _RollingConfig = ({
  RollingFigurePlan plan,
  int transitionId,
  TextStyle numberStyle,
  TextStyle unitStyle,
  TextScaler textScaler,
  double devicePixelRatio,
});

typedef _GlyphKey = (String char, bool isUnit);

typedef _BlurRow = ({
  List<_GlyphKey> keys,
  double sigma,
  double pad,
  double top,
  double height,
  double width,
});

class _RollingCanvas extends LeafRenderObjectWidget {
  const _RollingCanvas({required this.animation, required this.config});

  final Animation<double> animation;
  final _RollingConfig config;

  @override
  _RenderRollingCanvas createRenderObject(BuildContext context) =>
      _RenderRollingCanvas(animation: animation, config: config);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRollingCanvas renderObject,
  ) => renderObject.update(animation: animation, config: config);
}

class _GlyphSprite {
  _GlyphSprite({
    required this.painter,
    required this.size,
    required this.baseline,
  });

  final TextPainter painter;
  final Size size;
  final double baseline;
  Rect? sharpSrc;
  Rect? blurSrc;
  double blurPad = 0;
}

class _RenderRollingCanvas extends RenderBox {
  _RenderRollingCanvas({
    required Animation<double> animation,
    required _RollingConfig config,
  }) : _animation = animation,
       _config = config;

  Animation<double> _animation;
  _RollingConfig _config;
  final _sprites = <_GlyphKey, _GlyphSprite>{};
  final _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  ui.Image? _atlas;
  bool _dirty = true;
  double _height = 0;
  double _baseline = 0;
  double _startWidth = 0;
  double _endWidth = 0;
  double _laidOutWidth = 0;

  void update({
    required Animation<double> animation,
    required _RollingConfig config,
  }) {
    if (_animation != animation) {
      if (attached) {
        _animation.removeListener(_onTick);
        animation.addListener(_onTick);
      }
      _animation = animation;
    }
    final changed =
        _config.transitionId != config.transitionId ||
        _config.numberStyle != config.numberStyle ||
        _config.unitStyle != config.unitStyle ||
        _config.textScaler != config.textScaler ||
        _config.devicePixelRatio != config.devicePixelRatio;
    _config = config;
    if (changed) {
      _dirty = true;
      markNeedsLayout();
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(_onTick);
  }

  @override
  void detach() {
    _animation.removeListener(_onTick);
    super.detach();
  }

  @override
  void dispose() {
    _clearCache();
    super.dispose();
  }

  void _clearCache() {
    _atlas?.dispose();
    _atlas = null;
    for (final sprite in _sprites.values) {
      sprite.painter.dispose();
    }
    _sprites.clear();
  }

  double get _elapsedMs => _animation.value * _config.plan.cadence.totalMs;

  void _onTick() {
    if (!_dirty && (_startWidth - _endWidth).abs() > 0.05) {
      final width = _widthAt(_elapsedMs);
      if ((width - _laidOutWidth).abs() > 0.05) markNeedsLayout();
    }
    markNeedsPaint();
  }

  void _ensurePrepared() {
    if (!_dirty) return;
    _dirty = false;
    _clearCache();

    var maxAscent = 0.0;
    var maxDescent = 0.0;
    final changingNumber = <_GlyphKey>{};
    final changingUnit = <_GlyphKey>{};

    _GlyphSprite resolve(String char, bool isUnit) {
      return _sprites.putIfAbsent((char, isUnit), () {
        final painter = TextPainter(
          text: TextSpan(
            text: char,
            style: isUnit ? _config.unitStyle : _config.numberStyle,
          ),
          textDirection: TextDirection.ltr,
          textScaler: _config.textScaler,
          maxLines: 1,
        )..layout();
        final baseline = painter.computeDistanceToActualBaseline(
          TextBaseline.alphabetic,
        );
        maxAscent = math.max(maxAscent, baseline);
        maxDescent = math.max(maxDescent, painter.height - baseline);
        return _GlyphSprite(
          painter: painter,
          size: painter.size,
          baseline: baseline,
        );
      });
    }

    var startW = 0.0;
    var endW = 0.0;
    for (final slot in _config.plan.slots) {
      if (slot.before.isNotEmpty) {
        startW += resolve(slot.before, slot.isUnit).size.width;
        if (slot.changed && slot.before.trim().isNotEmpty) {
          (slot.isUnit ? changingUnit : changingNumber).add((
            slot.before,
            slot.isUnit,
          ));
        }
      }
      if (slot.after.isNotEmpty) {
        endW += resolve(slot.after, slot.isUnit).size.width;
        if (slot.changed && slot.after.trim().isNotEmpty) {
          (slot.isUnit ? changingUnit : changingNumber).add((
            slot.after,
            slot.isUnit,
          ));
        }
      }
    }
    _baseline = maxAscent;
    _height = maxAscent + maxDescent;
    _startWidth = startW;
    _endWidth = endW;

    final allChanging = [...changingNumber, ...changingUnit];
    if (allChanging.isNotEmpty) {
      _bakeAtlas(allChanging, changingNumber, changingUnit);
    }
  }

  _BlurRow _planBlurRow(
    Set<_GlyphKey> keys,
    TextStyle style,
    double top,
    double dpr,
  ) {
    final sigma = rollingFigureBlurSigma(
      _config.textScaler.scale(style.fontSize ?? 14.0),
    );
    final pad = (sigma * 3.0).ceilToDouble();
    final list = keys.toList();
    var x = 0.0;
    var rowH = 0.0;
    for (final key in list) {
      final sprite = _sprites[key]!;
      final cellW = sprite.size.width + pad * 2;
      final cellH = sprite.size.height + pad * 2;
      sprite
        ..blurPad = pad
        ..blurSrc = Rect.fromLTWH(x * dpr, top * dpr, cellW * dpr, cellH * dpr);
      x += cellW + _atlasGutter;
      rowH = math.max(rowH, cellH);
    }
    return (
      keys: list,
      sigma: sigma,
      pad: pad,
      top: top,
      height: rowH,
      width: x,
    );
  }

  void _bakeAtlas(
    List<_GlyphKey> allChanging,
    Set<_GlyphKey> changingNumber,
    Set<_GlyphKey> changingUnit,
  ) {
    final dpr = _config.devicePixelRatio.clamp(1.0, 4.0);
    final sharpOffsets = <_GlyphKey, Offset>{};
    var sharpW = 0.0;
    var sharpH = 0.0;
    for (final key in allChanging) {
      final sprite = _sprites[key]!;
      sharpOffsets[key] = Offset(sharpW, 0);
      sprite.sharpSrc = Rect.fromLTWH(
        sharpW * dpr,
        0,
        sprite.size.width * dpr,
        sprite.size.height * dpr,
      );
      sharpW += sprite.size.width + _atlasGutter;
      sharpH = math.max(sharpH, sprite.size.height);
    }

    var totalW = sharpW;
    var totalH = sharpH + _atlasGutter;
    final blurRows = <_BlurRow>[];
    for (final (keys, style) in [
      (changingNumber, _config.numberStyle),
      (changingUnit, _config.unitStyle),
    ]) {
      if (keys.isEmpty) continue;
      final row = _planBlurRow(keys, style, totalH, dpr);
      blurRows.add(row);
      totalW = math.max(totalW, row.width);
      totalH = row.top + row.height + _atlasGutter;
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(dpr);
    for (final entry in sharpOffsets.entries) {
      _sprites[entry.key]!.painter.paint(canvas, entry.value);
    }
    for (final row in blurRows) {
      canvas.saveLayer(
        Rect.fromLTWH(0, row.top, totalW, row.height),
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: row.sigma,
            sigmaY: row.sigma,
            tileMode: ui.TileMode.decal,
          ),
      );
      var x = 0.0;
      for (final key in row.keys) {
        final sprite = _sprites[key]!;
        sprite.painter.paint(canvas, Offset(x + row.pad, row.top + row.pad));
        x += sprite.size.width + row.pad * 2 + _atlasGutter;
      }
      canvas.restore();
    }

    final picture = recorder.endRecording();
    _atlas = picture.toImageSync(
      math.max(1, (totalW * dpr).ceil()),
      math.max(1, (totalH * dpr).ceil()),
    );
    picture.dispose();
  }

  double _widthAt(double elapsedMs) {
    final plan = _config.plan;
    var width = 0.0;
    for (var i = 0; i < plan.slots.length; i++) {
      final slot = plan.slots[i];
      final beforeW = slot.before.isEmpty
          ? 0.0
          : _sprites[(slot.before, slot.isUnit)]!.size.width;
      final afterW = slot.after.isEmpty
          ? 0.0
          : _sprites[(slot.after, slot.isUnit)]!.size.width;
      if (!slot.changed) {
        width += afterW;
      } else {
        final startMs = (i - plan.firstChanged) * plan.staggerStepMs;
        final t = ((elapsedMs - startMs) / plan.cadence.widthMs).clamp(
          0.0,
          1.0,
        );
        width += ui.lerpDouble(
          beforeW,
          afterW,
          rollingFigureWidthCurve.transform(t),
        )!;
      }
    }
    return width;
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    _ensurePrepared();
    return _widthAt(_elapsedMs);
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeMinIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) {
    _ensurePrepared();
    return _height;
  }

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    _ensurePrepared();
    return constraints.constrain(Size(_widthAt(_elapsedMs), _height));
  }

  @override
  void performLayout() {
    _ensurePrepared();
    _laidOutWidth = _widthAt(_elapsedMs);
    size = constraints.constrain(Size(_laidOutWidth, _height));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    _ensurePrepared();
    return _baseline;
  }

  void _paintSprite(
    Canvas canvas,
    _GlyphSprite sprite,
    double gx,
    double gy,
    double dyPx,
    double scale,
    double opacity,
    double blurMix,
  ) {
    final atlas = _atlas;
    final sharpSrc = sprite.sharpSrc;
    final blurSrc = sprite.blurSrc;
    if (atlas == null ||
        sharpSrc == null ||
        (blurMix < 0.02 && (scale - 1.0).abs() < 0.002 && opacity > 0.99)) {
      sprite.painter.paint(canvas, Offset(gx, gy + dyPx));
      return;
    }
    final center = Offset(
      gx + sprite.size.width / 2,
      gy + sprite.size.height / 2 + dyPx,
    );
    final blurAlpha = opacity * math.sqrt(blurMix.clamp(0.0, 1.0));
    if (blurSrc != null && blurAlpha > 0.01) {
      _spritePaint.color = const Color(0xFFFFFFFF).withValues(alpha: blurAlpha);
      canvas.drawImageRect(
        atlas,
        blurSrc,
        Rect.fromCenter(
          center: center,
          width: (sprite.size.width + sprite.blurPad * 2) * scale,
          height: (sprite.size.height + sprite.blurPad * 2) * scale,
        ),
        _spritePaint,
      );
    }
    final sharpAlpha = opacity * (1.0 - blurMix);
    if (sharpAlpha > 0.01) {
      _spritePaint.color = const Color(
        0xFFFFFFFF,
      ).withValues(alpha: sharpAlpha);
      canvas.drawImageRect(
        atlas,
        sharpSrc,
        Rect.fromCenter(
          center: center,
          width: sprite.size.width * scale,
          height: sprite.size.height * scale,
        ),
        _spritePaint,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _ensurePrepared();
    final plan = _config.plan;
    final canvas = context.canvas;
    final elapsedMs = _elapsedMs;
    var x = 0.0;

    for (var i = 0; i < plan.slots.length; i++) {
      final slot = plan.slots[i];
      if (!slot.changed) {
        if (slot.after.isNotEmpty) {
          final sprite = _sprites[(slot.after, slot.isUnit)]!;
          sprite.painter.paint(
            canvas,
            Offset(offset.dx + x, offset.dy + _baseline - sprite.baseline),
          );
          x += sprite.size.width;
        }
        continue;
      }

      final state = plan.evaluate(i, elapsedMs);
      final beforeSprite = slot.before.isEmpty
          ? null
          : _sprites[(slot.before, slot.isUnit)];
      final afterSprite = slot.after.isEmpty
          ? null
          : _sprites[(slot.after, slot.isUnit)];
      final beforeW = beforeSprite?.size.width ?? 0.0;
      final afterW = afterSprite?.size.width ?? 0.0;
      final slotW = ui.lerpDouble(beforeW, afterW, state.widthProgress)!;

      if (beforeSprite != null &&
          state.outOpacity > 0.01 &&
          slot.before.trim().isNotEmpty) {
        final dx = afterSprite != null ? (slotW - beforeW) / 2 : 0.0;
        _paintSprite(
          canvas,
          beforeSprite,
          offset.dx + x + dx,
          offset.dy + _baseline - beforeSprite.baseline,
          state.outDy * beforeSprite.size.height,
          state.outScale,
          state.outOpacity,
          state.outBlur,
        );
      }

      if (afterSprite != null &&
          state.inOpacity > 0.01 &&
          slot.after.trim().isNotEmpty) {
        final dx = beforeSprite != null ? (slotW - afterW) / 2 : 0.0;
        _paintSprite(
          canvas,
          afterSprite,
          offset.dx + x + dx,
          offset.dy + _baseline - afterSprite.baseline,
          state.inDy * afterSprite.size.height,
          state.inScale,
          state.inOpacity,
          state.inBlur,
        );
      }
      x += slotW;
    }
  }
}
