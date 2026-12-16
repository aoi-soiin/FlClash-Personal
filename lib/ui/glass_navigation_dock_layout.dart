import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

const dockBarHeight = 62.0;
const dockBarPadding = 4.0;
const dockEdgeMargin = 21.0;
const dockIconSize = 28.0;
const dockLabelGap = 1.0;
const dockLabelInset = 2.0;
const dockLabelSize = 10.0;
const dockLabelLeading = 12.0;
const dockContentLift = 1.0;
const dockMinLabelSize = 9.0;

Color neutralDockPlatterColor(ColorScheme colorScheme) {
  final dark = colorScheme.brightness == Brightness.dark;
  return dark
      ? const Color(0xFFFFFFFF).withValues(alpha: 0.11)
      : const Color(0xFF000000).withValues(alpha: 0.065);
}

const _minCell = 54.0;
const _titleRoom = 12.0;
const _crowdedOverlap = 20.0;
const _minFourLens = 94.0;
const _lensGrowth = 8.0;
const _lensMagnify = 0.16;
const _jellyAspect = 1.4;

typedef _Spread = ({
  double rest,
  double reach,
  double most,
  double loose,
  double slack,
});

const _fiveSpread = (
  rest: 8.25,
  reach: 34.0,
  most: 20.0,
  loose: 22.0,
  slack: 78.0,
);

_Spread _fourSpread({required bool shortTitles}) => (
  rest: shortTitles ? 40 / 3 : 28 / 3,
  reach: 40.0,
  most: 22.0,
  loose: 28.0,
  slack: 82.0,
);

@immutable
class DockLayout {
  DockLayout({required this.inset, required this.cells, required this.lenses})
    : centers = _centersOf(inset, cells);

  factory DockLayout.even(double span, int count, double lens) {
    if (count <= 1) {
      return DockLayout(
        inset: dockBarPadding,
        cells: [if (count == 1) math.max(span - dockBarPadding * 2, 0)],
        lenses: [if (count == 1) span],
      );
    }
    final overlap = (lens * count - span) / (count - 1);
    return DockLayout(
      inset: overlap / 2,
      cells: List.filled(count, math.max(lens - overlap, 0)),
      lenses: List.filled(count, lens),
    );
  }

  factory DockLayout.titled(double span, List<double> rooms, double overlap) {
    final room = math.max(span - overlap, 0.0);
    final total = rooms.fold(0.0, (sum, value) => sum + value);
    final cells = total <= room
        ? [for (final want in rooms) want * room / total]
        : _squeeze(rooms, room);
    return DockLayout(
      inset: overlap / 2,
      cells: cells,
      lenses: [for (final cell in cells) cell + overlap],
    );
  }

  final double inset;
  final List<double> cells;
  final List<double> lenses;
  final List<double> centers;

  int get _last => cells.length - 1;

  double cellStart(int index) => centers[index] - cells[index] / 2;

  static List<double> _centersOf(double inset, List<double> cells) {
    final centers = <double>[];
    var x = inset;
    for (final cell in cells) {
      centers.add(x + cell / 2);
      x += cell;
    }
    return centers;
  }

  static List<double> _squeeze(List<double> rooms, double room) {
    final floor = math.min(
      room / rooms.length,
      dockIconSize + dockLabelInset * 2,
    );
    final wide = rooms.toList()..sort((a, b) => b.compareTo(a));
    var cut = 0.0;
    var taken = 0.0;
    for (var count = 1; count <= wide.length; count++) {
      taken += wide[count - 1];
      cut = (taken - (room - (wide.length - count) * floor)) / count;
      if (count == wide.length || wide[count] - cut <= floor) break;
    }
    return [for (final want in rooms) math.max(want - cut, floor)];
  }

  double pitchAt(double position) {
    if (_last < 1) return cells.isEmpty ? 1 : cells.first;
    final index = position.floor().clamp(0, _last - 1);
    return centers[index + 1] - centers[index];
  }

  double centerAt(double position) {
    if (cells.isEmpty) return 0;
    if (_last < 1) return centers.first + position * pitchAt(0);
    final index = position.floor().clamp(0, _last - 1);
    return centers[index] + (position - index) * pitchAt(position);
  }

  double lensAt(double position) {
    if (cells.isEmpty) return 0;
    final clamped = position.clamp(0.0, _last.toDouble());
    final index = clamped.floor();
    if (index >= _last) return lenses[_last];
    return lerpDouble(lenses[index], lenses[index + 1], clamped - index)!;
  }

  int indexAt(double dx) {
    var end = inset;
    for (var index = 0; index < _last; index++) {
      end += cells[index];
      if (dx < end) return index;
    }
    return math.max(_last, 0);
  }

  double positionOf(double dx) {
    if (cells.isEmpty) return 0;
    var index = 0;
    while (index < _last - 1 && dx > centers[index + 1]) {
      index++;
    }
    return index + (dx - centers[index]) / pitchAt(index.toDouble());
  }

  Rect lensRect({
    required double position,
    required double stretch,
    required double height,
    required double lift,
  }) {
    final growth = _lensGrowth * 2 * lift;
    final width = (lensAt(position) + growth) * (1 + stretch);
    final lensHeight = (height + growth) * (1 - stretch * _jellyAspect);
    return Rect.fromLTWH(
      centerAt(position) - width / 2,
      (height - lensHeight) / 2,
      width,
      lensHeight,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DockLayout &&
      other.inset == inset &&
      listEquals(other.cells, cells) &&
      listEquals(other.lenses, lenses);

  @override
  int get hashCode =>
      Object.hash(inset, Object.hashAll(cells), Object.hashAll(lenses));
}

DockLayout computeDockLayout(double span, List<double> titles) {
  final count = titles.length;
  if (count <= 3) {
    return DockLayout.even(
      span,
      count,
      (span + dockBarPadding * 2 * (count - 1)) / math.max(count, 1),
    );
  }
  final widest = titles.reduce(math.max);
  final rooms = [
    for (final title in titles) math.max(_minCell, title + _titleRoom),
  ];
  final shortTitles = widest + _titleRoom <= _minCell;
  final spread = count == 4
      ? _fourSpread(shortTitles: shortTitles)
      : _fiveSpread;
  final wanted = rooms.reduce((sum, room) => sum + room);
  if (span < wanted + spread.slack) {
    return DockLayout.titled(span, rooms, _crowdedOverlap);
  }
  final lens = math.max(
    (span + spread.rest * (count - 1)) / count,
    widest + spread.reach,
  );
  if ((lens * count - span) / (count - 1) > spread.most) {
    return DockLayout.titled(span, rooms, spread.loose);
  }
  return DockLayout.even(
    span,
    count,
    count == 4 && shortTitles ? math.max(lens, _minFourLens) : lens,
  );
}

({double width, double height}) measureDockLabel(
  BuildContext context,
  String label,
  TextStyle style,
) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
    maxLines: 1,
  )..layout();
  final size = (width: painter.width, height: painter.height);
  painter.dispose();
  return size;
}

class DockSpring extends ChangeNotifier implements ValueListenable<double> {
  DockSpring(TickerProvider vsync, this._value, {this.rest = 1e-3}) {
    _ticker = vsync.createTicker(_tick);
  }

  final double rest;
  late final Ticker _ticker;
  double _value;
  double _target = 0;
  SpringSimulation? _simulation;
  SpringDescription? _spring;
  double _now = 0;
  double _start = 0;

  @override
  double get value => _value;

  double get target => _simulation == null ? _value : _target;

  double get velocity => _simulation?.dx(_now - _start) ?? 0;

  double get acceleration {
    final spring = _spring;
    if (_simulation == null || spring == null) return 0;
    return (spring.stiffness * (_target - _value) - spring.damping * velocity) /
        spring.mass;
  }

  void springTo(double target, SpringDescription spring) {
    _simulation = SpringSimulation(
      spring,
      _value,
      target,
      velocity,
      tolerance: Tolerance(
        distance: rest,
        velocity: rest * math.sqrt(spring.stiffness / spring.mass),
      ),
    );
    _spring = spring;
    _target = target;
    if (_ticker.isActive) {
      _start = _now;
      return;
    }
    _now = _start = 0;
    _ticker.start();
  }

  void jumpTo(double value) {
    _simulation = null;
    _ticker.stop();
    _value = value;
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final simulation = _simulation!;
    final time = _now - _start;
    if (simulation.isDone(time)) {
      _value = _target;
      _simulation = null;
      _ticker.stop();
    } else {
      _value = simulation.x(time);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

enum DockLensPart { both, outside, inside }

class DockLensTint extends SingleChildRenderObjectWidget {
  const DockLensTint({
    super.key,
    required this.part,
    required this.lens,
    required this.slots,
    required this.jelly,
    required this.lift,
    required this.index,
    required this.color,
    required this.textDirection,
    super.child,
  });

  final DockLensPart part;
  final DockSpring lens;
  final DockLayout slots;
  final ValueListenable<double> jelly;
  final ValueListenable<double> lift;
  final int index;
  final Color color;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderDockLensTint(
    part: part,
    lens: lens,
    slots: slots,
    jelly: jelly,
    lift: lift,
    index: index,
    color: color,
    textDirection: textDirection,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderDockLensTint)
      ..part = part
      ..lens = lens
      ..slots = slots
      ..jelly = jelly
      ..lift = lift
      ..index = index
      ..color = color
      ..textDirection = textDirection;
  }
}

class _RenderDockLensTint extends RenderProxyBox {
  _RenderDockLensTint({
    required DockLensPart part,
    required DockSpring lens,
    required DockLayout slots,
    required ValueListenable<double> jelly,
    required ValueListenable<double> lift,
    required int index,
    required Color color,
    required TextDirection textDirection,
  }) : _part = part,
       _lens = lens,
       _slots = slots,
       _jelly = jelly,
       _lift = lift,
       _index = index,
       _color = color,
       _textDirection = textDirection;

  final _outside = LayerHandle<ClipPathLayer>();
  final _inside = LayerHandle<ClipPathLayer>();
  final _tint = LayerHandle<ColorFilterLayer>();
  final _insideMotion = LayerHandle<TransformLayer>();

  DockLensPart _part;
  set part(DockLensPart value) {
    if (value == _part) return;
    _part = value;
    markNeedsPaint();
  }

  DockSpring _lens;
  set lens(DockSpring value) {
    if (value == _lens) return;
    if (attached) {
      _lens.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _lens = value;
    markNeedsPaint();
  }

  DockLayout _slots;
  set slots(DockLayout value) {
    if (value == _slots) return;
    _slots = value;
    markNeedsPaint();
  }

  ValueListenable<double> _jelly;
  set jelly(ValueListenable<double> value) {
    if (value == _jelly) return;
    if (attached) {
      _jelly.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _jelly = value;
    markNeedsPaint();
  }

  ValueListenable<double> _lift;
  set lift(ValueListenable<double> value) {
    if (value == _lift) return;
    if (attached) {
      _lift.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _lift = value;
    markNeedsPaint();
  }

  int _index;
  set index(int value) {
    if (value == _index) return;
    _index = value;
    markNeedsPaint();
  }

  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _lens.addListener(markNeedsPaint);
    _jelly.addListener(markNeedsPaint);
    _lift.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _lens.removeListener(markNeedsPaint);
    _jelly.removeListener(markNeedsPaint);
    _lift.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _outside.layer = null;
    _inside.layer = null;
    _tint.layer = null;
    _insideMotion.layer = null;
    super.dispose();
  }

  Rect get _lensBounds {
    final rect = _slots
        .lensRect(
          position: _lens.value,
          stretch: _jelly.value,
          height: size.height,
          lift: _lift.value,
        )
        .shift(Offset(-_slots.cellStart(_index), 0));
    return _textDirection == TextDirection.ltr
        ? rect
        : Rect.fromLTRB(
            size.width - rect.right,
            rect.top,
            size.width - rect.left,
            rect.bottom,
          );
  }

  Matrix4? _magnifyMatrix(double scale) {
    if (scale == 1) return null;
    final center = size.center(Offset.zero);
    return Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(center.dx * (1 - scale), center.dy * (1 - scale), 0);
  }

  void _paintMagnified(
    PaintingContext context,
    Offset offset,
    Matrix4? motion,
  ) {
    if (motion == null) {
      _insideMotion.layer = null;
      super.paint(context, offset);
      return;
    }
    _insideMotion.layer = context.pushTransform(
      needsCompositing,
      offset,
      motion,
      super.paint,
      oldLayer: _insideMotion.layer,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    final magnified = _magnifyMatrix(1 + _lensMagnify * _lift.value);
    final bounds = Offset.zero & size;
    final movedMagnified = magnified == null
        ? bounds
        : MatrixUtils.transformRect(magnified, bounds);
    final lensBounds = _lensBounds;
    final reached = Rect.fromLTRB(
      lensBounds.left + dockBarPadding,
      lensBounds.top,
      lensBounds.right - dockBarPadding,
      lensBounds.bottom,
    );
    final outside = _part != DockLensPart.inside;
    final inside = _part != DockLensPart.outside;
    if (!reached.overlaps(bounds) && !reached.overlaps(movedMagnified)) {
      _outside.layer = null;
      _inside.layer = null;
      _tint.layer = null;
      _insideMotion.layer = null;
      if (outside) super.paint(context, offset);
      return;
    }
    final reach = bounds.inflate(dockLabelInset);
    final lens = AppShape.full.getOuterPath(lensBounds);
    if (outside) {
      _outside.layer = context.pushClipPath(
        needsCompositing,
        offset,
        reach,
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(reach)
          ..addPath(lens, Offset.zero),
        super.paint,
        oldLayer: _outside.layer,
      );
    } else {
      _outside.layer = null;
    }
    if (inside) {
      _inside.layer = context.pushClipPath(
        needsCompositing,
        offset,
        lensBounds,
        lens,
        (context, offset) =>
            _paintTinted(context, offset, lensBounds, magnified),
        oldLayer: _inside.layer,
      );
    } else {
      _inside.layer = null;
      _tint.layer = null;
      _insideMotion.layer = null;
    }
  }

  void _paintTinted(
    PaintingContext context,
    Offset offset,
    Rect lensBounds,
    Matrix4? motion,
  ) {
    final filter = ColorFilter.mode(_color, BlendMode.srcIn);
    if (needsCompositing) {
      _tint.layer = context.pushColorFilter(
        offset,
        filter,
        (context, offset) => _paintMagnified(context, offset, motion),
        oldLayer: _tint.layer,
      );
      return;
    }
    _tint.layer = null;
    final canvas = context.canvas
      ..saveLayer(lensBounds.shift(offset), Paint()..colorFilter = filter);
    _paintMagnified(context, offset, motion);
    canvas.restore();
  }
}

class DockPressTransform extends SingleChildRenderObjectWidget {
  const DockPressTransform({
    super.key,
    required this.lift,
    required this.pull,
    super.child,
  });

  final double lift;
  final Offset pull;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDockPressTransform(lift: lift, pull: pull);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderDockPressTransform)
      ..lift = lift
      ..pull = pull;
  }
}

class _RenderDockPressTransform extends RenderProxyBox {
  _RenderDockPressTransform({required double lift, required Offset pull})
    : _lift = lift,
      _pull = pull;

  double _lift;
  Offset _pull;

  set lift(double value) {
    if (value == _lift) return;
    _lift = value;
    markNeedsPaint();
  }

  set pull(Offset value) {
    if (value == _pull) return;
    _pull = value;
    markNeedsPaint();
  }

  Matrix4 get _transform {
    final panel = Offset.zero & size;
    final swell =
        1 + _lift * ElasticPress.growthOf(panel.longestSide, maxGrowth: 16.0);
    final scaleX = swell * (1 + _pull.dx.abs() / panel.width * 0.5);
    final scaleY = swell * (1 + _pull.dy.abs() / panel.height * 0.5);
    final center = panel.center;
    return Matrix4.diagonal3Values(scaleX, scaleY, 1)..setTranslationRaw(
      center.dx * (1 - scaleX) + _pull.dx,
      center.dy * (1 - scaleY) + _pull.dy,
      0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || size.isEmpty || (_lift == 0 && _pull == Offset.zero)) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
    );
  }
}
