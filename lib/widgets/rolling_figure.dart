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
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
    value: 1,
  );
  String _previous = '';
  double _direction = 1;

  @override
  void didUpdateWidget(RollingFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.label == oldWidget.label) return;
    if (_motion.value >= 0.25) _previous = oldWidget.label;
    _direction = widget.value >= oldWidget.value ? 1 : -1;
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
    return AnimatedBuilder(
      animation: _motion,
      child: text,
      builder: (context, child) {
        if (_motion.isCompleted || _previous == widget.label) return child!;
        final (oldNumber, oldUnit) = _parts(_previous);
        final t = Curves.easeOutCubic.transform(_motion.value);
        final length = number.length > oldNumber.length
            ? number.length
            : oldNumber.length;
        final before = oldNumber.padLeft(length);
        final after = number.padLeft(length);
        final unitStyle = widget.unitStyle ?? widget.style;
        return Semantics(
          label: widget.label,
          excludeSemantics: true,
          child: Row(
            textDirection: TextDirection.ltr,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (var i = 0; i < length; i++)
                if (before[i] == after[i])
                  Text(after[i], style: widget.style)
                else
                  _slot(before[i], after[i], widget.style, t, _direction),
              if (unit == oldUnit)
                Text(unit, style: unitStyle)
              else
                _slot(oldUnit, unit, unitStyle, t, 0),
            ],
          ),
        );
      },
    );
  }

  Widget _slot(
    String before,
    String after,
    TextStyle style,
    double t,
    double direction,
  ) {
    return ClipRect(
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          for (final (label, offset, opacity) in [
            (before, -t, 1 - t),
            (after, 1 - t, t),
          ])
            if (label.isNotEmpty && label != ' ')
              Align(
                heightFactor: 1,
                widthFactor: before.trim().isEmpty || after.trim().isEmpty
                    ? opacity
                    : 1,
                alignment: Alignment.centerLeft,
                child: FractionalTranslation(
                  translation: Offset(0, offset * direction),
                  child: Opacity(
                    opacity: opacity,
                    child: Text(label, style: style),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
