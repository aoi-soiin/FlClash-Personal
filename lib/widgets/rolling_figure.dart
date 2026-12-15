import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class RollingFigure extends StatefulWidget {
  const RollingFigure({
    super.key,
    required this.value,
    required this.label,
    required this.style,
    this.unitStyle,
  });

  final int value;
  final String label;
  final TextStyle style;
  final TextStyle? unitStyle;

  @override
  State<RollingFigure> createState() => _RollingFigureState();
}

class _RollingFigureState extends State<RollingFigure>
    with SingleTickerProviderStateMixin {
  static const _totalMs = 360.0;
  static const _maxSlotMs = 250.0;
  static const _staggerMs = 24.0;
  static const _maxStaggerSpanMs = 156.0;
  static const _travel = 0.42;
  static const _minScale = 0.80;
  static const _outEnd = 0.68;
  static const _inStart = 0.10;
  static const _inOpacitySpan = 0.68;
  static const _blurThreshold = 0.08;
  static const _curve = Cubic(0.22, 0.9, 0.3, 1.0);

  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    value: 1,
  );
  String _previous = '';
  List<_Slot> _slots = const [];
  int _firstChanged = 0;
  double _staggerStepMs = _staggerMs;
  double _slotDurationMs = _maxSlotMs;

  @override
  void didUpdateWidget(RollingFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.label == oldWidget.label) return;
    if (_motion.value >= 0.25) _previous = oldWidget.label;
    if (_previous == widget.label) {
      _slots = const [];
      _motion.value = 1;
      return;
    }
    _prepareTransition(_previous, widget.label);
    _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  static final _unitStart = RegExp(r'[^0-9.,]');

  static (String, String) _parts(String label) {
    final split = label.indexOf(_unitStart);
    return split < 0
        ? (label, '')
        : (label.substring(0, split), label.substring(split));
  }

  static List<String> _chars(String text) =>
      text.isEmpty ? const [] : text.runes.map(String.fromCharCode).toList();

  static (String, String, String) _splitDecimal(String number) {
    final dot = number.indexOf('.');
    if (dot < 0) return (number, '', '');
    return (number.substring(0, dot), '.', number.substring(dot + 1));
  }

  static void _appendLeftAligned(
    List<_Slot> out,
    List<String> oldChars,
    List<String> newChars, {
    required bool isUnit,
  }) {
    final length = math.max(oldChars.length, newChars.length);
    for (var i = 0; i < length; i++) {
      out.add(
        _Slot(
          before: i < oldChars.length ? oldChars[i] : '',
          after: i < newChars.length ? newChars[i] : '',
          isUnit: isUnit,
        ),
      );
    }
  }

  static List<_Slot> _buildSlots(String previous, String current) {
    final (oldNumber, oldUnit) = _parts(previous);
    final (newNumber, newUnit) = _parts(current);
    final slots = <_Slot>[];

    final (oldInt, oldDot, oldFrac) = _splitDecimal(oldNumber);
    final (newInt, newDot, newFrac) = _splitDecimal(newNumber);
    _appendLeftAligned(slots, _chars(oldInt), _chars(newInt), isUnit: false);
    if (oldDot.isNotEmpty || newDot.isNotEmpty) {
      slots.add(_Slot(before: oldDot, after: newDot, isUnit: false));
    }
    _appendLeftAligned(slots, _chars(oldFrac), _chars(newFrac), isUnit: false);

    final oldUnitChars = _chars(oldUnit);
    final newUnitChars = _chars(newUnit);
    final minUnit = math.min(oldUnitChars.length, newUnitChars.length);
    var prefix = 0;
    while (prefix < minUnit && oldUnitChars[prefix] == newUnitChars[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (prefix + suffix < minUnit &&
        oldUnitChars[oldUnitChars.length - 1 - suffix] ==
            newUnitChars[newUnitChars.length - 1 - suffix]) {
      suffix++;
    }
    for (var i = 0; i < prefix; i++) {
      slots.add(
        _Slot(before: newUnitChars[i], after: newUnitChars[i], isUnit: true),
      );
    }
    _appendLeftAligned(
      slots,
      oldUnitChars.sublist(prefix, oldUnitChars.length - suffix),
      newUnitChars.sublist(prefix, newUnitChars.length - suffix),
      isUnit: true,
    );
    for (var i = newUnitChars.length - suffix; i < newUnitChars.length; i++) {
      slots.add(
        _Slot(before: newUnitChars[i], after: newUnitChars[i], isUnit: true),
      );
    }
    return slots;
  }

  void _prepareTransition(String previous, String current) {
    _slots = _buildSlots(previous, current);
    var first = -1;
    var last = -1;
    for (var i = 0; i < _slots.length; i++) {
      if (_slots[i].changed) {
        if (first < 0) first = i;
        last = i;
      }
    }
    if (first < 0) {
      _firstChanged = 0;
      _staggerStepMs = 0;
      _slotDurationMs = _maxSlotMs;
      return;
    }
    _firstChanged = first;
    final span = last - first;
    if (span == 0) {
      _staggerStepMs = 0;
      _slotDurationMs = _maxSlotMs;
    } else {
      final totalStagger = math.min(span * _staggerMs, _maxStaggerSpanMs);
      _staggerStepMs = totalStagger / span;
      _slotDurationMs = math.min(_maxSlotMs, _totalMs - totalStagger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (number, unit) = _parts(widget.label);
    final text = Text.rich(
      TextSpan(
        text: number,
        style: widget.style,
        children: [TextSpan(text: unit, style: widget.unitStyle)],
      ),
      maxLines: 1,
    );
    if (MediaQuery.disableAnimationsOf(context)) return text;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _motion,
        child: text,
        builder: (context, child) {
          if (_motion.isCompleted ||
              _previous == widget.label ||
              _slots.isEmpty) {
            return child!;
          }
          final defaultStyle = DefaultTextStyle.of(context).style;
          final numberStyle = defaultStyle.merge(widget.style);
          final unitStyle = defaultStyle.merge(
            widget.unitStyle ?? widget.style,
          );
          final elapsedMs = _motion.value * _totalMs;
          return Semantics(
            label: widget.label,
            excludeSemantics: true,
            child: Row(
              textDirection: TextDirection.ltr,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                for (var i = 0; i < _slots.length; i++)
                  _buildSlot(
                    _slots[i],
                    i,
                    elapsedMs,
                    _slots[i].isUnit ? unitStyle : numberStyle,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSlot(_Slot slot, int index, double elapsedMs, TextStyle style) {
    if (!slot.changed) {
      return Text(slot.after, style: style);
    }
    final startMs = (index - _firstChanged) * _staggerStepMs;
    final raw = ((elapsedMs - startMs) / _slotDurationMs).clamp(0.0, 1.0);
    final widthProgress = _curve.transform(raw);
    final maxSigma = ((style.fontSize ?? 14.0) * 0.095).clamp(0.8, 2.8);

    final outPhase = (raw / _outEnd).clamp(0.0, 1.0);
    final outEase = Curves.easeInOutCubic.transform(outPhase);
    final outOpacity = 1.0 - outEase;
    final outDy = _travel * outEase;
    final outScale = ui.lerpDouble(1.0, _minScale, outEase)!;
    final outSigma = maxSigma * Curves.easeOut.transform(outPhase);

    final inMovePhase = ((raw - _inStart) / (1.0 - _inStart)).clamp(0.0, 1.0);
    final inMotion = _curve.transform(inMovePhase);
    final inPhase = ((raw - _inStart) / _inOpacitySpan).clamp(0.0, 1.0);
    final inEase = Curves.easeOut.transform(inPhase);
    final inOpacity = inEase;
    final inDy = -_travel * (1.0 - inMotion);
    final inScale = ui.lerpDouble(_minScale, 1.0, inMotion)!;
    final inSigma = maxSigma * (1.0 - inEase);

    final hasBefore = slot.before.isNotEmpty;
    final hasAfter = slot.after.isNotEmpty;
    final paintBefore = hasBefore && outOpacity > 0.01;
    final paintAfter = hasAfter && inOpacity > 0.01;

    return _SlotBox(
      progress: widthProgress,
      hasBefore: hasBefore,
      hasAfter: hasAfter,
      paintBefore: paintBefore,
      paintAfter: paintAfter,
      children: [
        if (hasBefore)
          paintBefore
              ? _glyph(
                  slot.before,
                  style,
                  dy: outDy,
                  scale: outScale,
                  opacity: outOpacity,
                  sigma: outSigma,
                )
              : Text(slot.before, style: style),
        if (hasAfter)
          paintAfter
              ? _glyph(
                  slot.after,
                  style,
                  dy: inDy,
                  scale: inScale,
                  opacity: inOpacity,
                  sigma: inSigma,
                )
              : Text(slot.after, style: style),
      ],
    );
  }

  Widget _glyph(
    String label,
    TextStyle style, {
    required double dy,
    required double scale,
    required double opacity,
    required double sigma,
  }) {
    final baseColor = style.color;
    final useColorAlpha = baseColor != null && style.foreground == null;
    final textStyle = useColorAlpha
        ? style.copyWith(
            color: baseColor.withValues(alpha: baseColor.a * opacity),
          )
        : style;
    Widget child = Text(label, style: textStyle);
    if (!useColorAlpha && opacity < 1.0) {
      child = Opacity(opacity: opacity, child: child);
    }
    child = ImageFiltered(
      enabled: sigma >= _blurThreshold,
      imageFilter: ui.ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: ui.TileMode.decal,
      ),
      child: child,
    );
    return FractionalTranslation(
      translation: Offset(0, dy),
      child: Transform.scale(scale: scale, child: child),
    );
  }
}

class _Slot {
  const _Slot({
    required this.before,
    required this.after,
    required this.isUnit,
  });

  final String before;
  final String after;
  final bool isUnit;

  bool get changed => before != after;
}

class _SlotParentData extends ContainerBoxParentData<RenderBox> {}

class _SlotBox extends MultiChildRenderObjectWidget {
  const _SlotBox({
    required this.progress,
    required this.hasBefore,
    required this.hasAfter,
    required this.paintBefore,
    required this.paintAfter,
    required super.children,
  });

  final double progress;
  final bool hasBefore;
  final bool hasAfter;
  final bool paintBefore;
  final bool paintAfter;

  @override
  _RenderSlotBox createRenderObject(BuildContext context) => _RenderSlotBox(
    progress: progress,
    hasBefore: hasBefore,
    hasAfter: hasAfter,
    paintBefore: paintBefore,
    paintAfter: paintAfter,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSlotBox renderObject) {
    renderObject
      ..progress = progress
      ..hasBefore = hasBefore
      ..hasAfter = hasAfter
      ..paintBefore = paintBefore
      ..paintAfter = paintAfter;
  }
}

class _RenderSlotBox extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SlotParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SlotParentData> {
  _RenderSlotBox({
    required double progress,
    required bool hasBefore,
    required bool hasAfter,
    required bool paintBefore,
    required bool paintAfter,
  }) : _progress = progress,
       _hasBefore = hasBefore,
       _hasAfter = hasAfter,
       _paintBefore = paintBefore,
       _paintAfter = paintAfter;

  double _progress;
  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsLayout();
  }

  bool _hasBefore;
  set hasBefore(bool value) {
    if (_hasBefore == value) return;
    _hasBefore = value;
    markNeedsLayout();
  }

  bool _hasAfter;
  set hasAfter(bool value) {
    if (_hasAfter == value) return;
    _hasAfter = value;
    markNeedsLayout();
  }

  bool _paintBefore;
  set paintBefore(bool value) {
    if (_paintBefore == value) return;
    _paintBefore = value;
    markNeedsPaint();
  }

  bool _paintAfter;
  set paintAfter(bool value) {
    if (_paintAfter == value) return;
    _paintAfter = value;
    markNeedsPaint();
  }

  RenderBox? get _beforeChild => _hasBefore ? firstChild : null;
  RenderBox? get _afterChild => _hasAfter ? lastChild : null;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlotParentData) {
      child.parentData = _SlotParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final beforeW = _beforeChild?.getMinIntrinsicWidth(height) ?? 0.0;
    final afterW = _afterChild?.getMinIntrinsicWidth(height) ?? 0.0;
    return ui.lerpDouble(beforeW, afterW, _progress)!;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final beforeW = _beforeChild?.getMaxIntrinsicWidth(height) ?? 0.0;
    final afterW = _afterChild?.getMaxIntrinsicWidth(height) ?? 0.0;
    return ui.lerpDouble(beforeW, afterW, _progress)!;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final beforeH = _beforeChild?.getMinIntrinsicHeight(width) ?? 0.0;
    final afterH = _afterChild?.getMinIntrinsicHeight(width) ?? 0.0;
    return math.max(beforeH, afterH);
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final beforeH = _beforeChild?.getMaxIntrinsicHeight(width) ?? 0.0;
    final afterH = _afterChild?.getMaxIntrinsicHeight(width) ?? 0.0;
    return math.max(beforeH, afterH);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = constraints.loosen();
    final beforeSize = _beforeChild?.getDryLayout(loose) ?? Size.zero;
    final afterSize = _afterChild?.getDryLayout(loose) ?? Size.zero;
    return constraints.constrain(
      Size(
        ui.lerpDouble(beforeSize.width, afterSize.width, _progress)!,
        math.max(beforeSize.height, afterSize.height),
      ),
    );
  }

  @override
  void performLayout() {
    final loose = constraints.loosen();
    final before = _beforeChild;
    final after = _afterChild;
    before?.layout(loose, parentUsesSize: true);
    after?.layout(loose, parentUsesSize: true);
    final beforeSize = before?.size ?? Size.zero;
    final afterSize = after?.size ?? Size.zero;
    final width = ui.lerpDouble(beforeSize.width, afterSize.width, _progress)!;
    final height = math.max(beforeSize.height, afterSize.height);
    size = constraints.constrain(Size(width, height));
    if (before != null) {
      final dx = _hasAfter ? (size.width - beforeSize.width) / 2 : 0.0;
      (before.parentData! as _SlotParentData).offset = Offset(
        dx,
        (size.height - beforeSize.height) / 2,
      );
    }
    if (after != null) {
      final dx = _hasBefore ? (size.width - afterSize.width) / 2 : 0.0;
      (after.parentData! as _SlotParentData).offset = Offset(
        dx,
        (size.height - afterSize.height) / 2,
      );
    }
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final child = _afterChild ?? _beforeChild;
    if (child == null) return null;
    final distance = child.getDistanceToActualBaseline(baseline);
    if (distance == null) return null;
    return distance + (child.parentData! as _SlotParentData).offset.dy;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final before = _beforeChild;
    if (_paintBefore && before != null) {
      context.paintChild(
        before,
        offset + (before.parentData! as _SlotParentData).offset,
      );
    }
    final after = _afterChild;
    if (_paintAfter && after != null) {
      context.paintChild(
        after,
        offset + (after.parentData! as _SlotParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;
}
