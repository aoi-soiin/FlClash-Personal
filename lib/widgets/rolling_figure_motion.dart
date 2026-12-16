import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

const rollingFigureTotalMs = 580.0;
const rollingFigureWidthMs = 300.0;
const rollingFigureWidthCurve = Cubic(0.22, 1.0, 0.36, 1.0);

enum RollingFigureCadence {
  relaxed(
    totalMs: rollingFigureTotalMs,
    widthMs: rollingFigureWidthMs,
    staggerMs: 36.0,
    maxStaggerSpanMs: 210.0,
    exitMs: 190.0,
    enterDelayMs: 44.0,
    enterFadeMs: 145.0,
    enterBlurMs: 175.0,
  ),
  live(
    totalMs: 300.0,
    widthMs: 180.0,
    staggerMs: 20.0,
    maxStaggerSpanMs: 80.0,
    exitMs: 110.0,
    enterDelayMs: 24.0,
    enterFadeMs: 85.0,
    enterBlurMs: 105.0,
  );

  const RollingFigureCadence({
    required this.totalMs,
    required this.widthMs,
    required this.staggerMs,
    required this.maxStaggerSpanMs,
    required this.exitMs,
    required this.enterDelayMs,
    required this.enterFadeMs,
    required this.enterBlurMs,
  });

  final double totalMs;
  final double widthMs;
  final double staggerMs;
  final double maxStaggerSpanMs;
  final double exitMs;
  final double enterDelayMs;
  final double enterFadeMs;
  final double enterBlurMs;

  Duration get duration => Duration(milliseconds: totalMs.round());
}

const _travel = 0.48;
const _exitScale = 0.74;
const _enterStartScale = 0.74;

final _relaxedEnterSim = SpringSimulation(
  SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 310),
    bounce: 0.26,
  ),
  0.0,
  1.0,
  0.0,
);
final _liveEnterSim = SpringSimulation(
  SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 175),
    bounce: 0.20,
  ),
  0.0,
  1.0,
  0.0,
);
final _unitStart = RegExp(r'[^0-9.,]');

typedef RollingSlotSnapshot = ({
  String before,
  String after,
  bool changed,
  double widthProgress,
  double outDy,
  double outScale,
  double outOpacity,
  double outBlur,
  double inDy,
  double inScale,
  double inOpacity,
  double inBlur,
});

(String, String) splitRollingLabel(String label) {
  final split = label.indexOf(_unitStart);
  return split <= 0
      ? (label, '')
      : (label.substring(0, split), label.substring(split));
}

double rollingFigureBlurSigma(double fontSize) =>
    math.max(0.067 * fontSize, 0.171 * fontSize - 2.1).clamp(0.8, 3.0);

List<String> _chars(String text) =>
    text.isEmpty ? const [] : text.runes.map(String.fromCharCode).toList();

(String, String, String) _splitDecimal(String number) {
  final dot = number.indexOf('.');
  return dot < 0
      ? (number, '', '')
      : (number.substring(0, dot), '.', number.substring(dot + 1));
}

class RollingSlot {
  const RollingSlot({
    required this.before,
    required this.after,
    required this.isUnit,
  });

  final String before;
  final String after;
  final bool isUnit;

  bool get changed => before != after;
}

class RollingFigurePlan {
  const RollingFigurePlan({
    required this.slots,
    required this.firstChanged,
    required this.staggerStepMs,
    this.cadence = RollingFigureCadence.relaxed,
  });

  static const empty = RollingFigurePlan(
    slots: [],
    firstChanged: 0,
    staggerStepMs: 0,
  );

  final List<RollingSlot> slots;
  final int firstChanged;
  final double staggerStepMs;
  final RollingFigureCadence cadence;

  static void _appendLeftAligned(
    List<RollingSlot> out,
    List<String> oldChars,
    List<String> newChars, {
    required bool isUnit,
  }) {
    final length = math.max(oldChars.length, newChars.length);
    for (var i = 0; i < length; i++) {
      out.add(
        RollingSlot(
          before: i < oldChars.length ? oldChars[i] : '',
          after: i < newChars.length ? newChars[i] : '',
          isUnit: isUnit,
        ),
      );
    }
  }

  static RollingFigurePlan build(
    String previous,
    String current, {
    RollingFigureCadence cadence = RollingFigureCadence.relaxed,
  }) {
    final (oldNumber, oldUnit) = splitRollingLabel(previous);
    final (newNumber, newUnit) = splitRollingLabel(current);
    final slots = <RollingSlot>[];

    final (oldInt, oldDot, oldFrac) = _splitDecimal(oldNumber);
    final (newInt, newDot, newFrac) = _splitDecimal(newNumber);
    _appendLeftAligned(slots, _chars(oldInt), _chars(newInt), isUnit: false);
    if (oldDot.isNotEmpty || newDot.isNotEmpty) {
      slots.add(RollingSlot(before: oldDot, after: newDot, isUnit: false));
    }
    _appendLeftAligned(slots, _chars(oldFrac), _chars(newFrac), isUnit: false);

    final oldU = _chars(oldUnit);
    final newU = _chars(newUnit);
    final minU = math.min(oldU.length, newU.length);
    var prefix = 0;
    while (prefix < minU && oldU[prefix] == newU[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (prefix + suffix < minU &&
        oldU[oldU.length - 1 - suffix] == newU[newU.length - 1 - suffix]) {
      suffix++;
    }
    for (var i = 0; i < prefix; i++) {
      slots.add(RollingSlot(before: newU[i], after: newU[i], isUnit: true));
    }
    _appendLeftAligned(
      slots,
      oldU.sublist(prefix, oldU.length - suffix),
      newU.sublist(prefix, newU.length - suffix),
      isUnit: true,
    );
    for (var i = newU.length - suffix; i < newU.length; i++) {
      slots.add(RollingSlot(before: newU[i], after: newU[i], isUnit: true));
    }

    var first = -1;
    var last = -1;
    for (var i = 0; i < slots.length; i++) {
      if (slots[i].changed) {
        if (first < 0) first = i;
        last = i;
      }
    }
    if (first < 0) {
      return RollingFigurePlan(
        slots: slots,
        firstChanged: 0,
        staggerStepMs: 0,
        cadence: cadence,
      );
    }
    final span = last - first;
    final staggerStepMs = span == 0
        ? 0.0
        : math.min(span * cadence.staggerMs, cadence.maxStaggerSpanMs) / span;
    return RollingFigurePlan(
      slots: slots,
      firstChanged: first,
      staggerStepMs: staggerStepMs,
      cadence: cadence,
    );
  }

  RollingSlotSnapshot evaluate(int index, double elapsedMs) {
    final slot = slots[index];
    if (!slot.changed) {
      return (
        before: slot.before,
        after: slot.after,
        changed: false,
        widthProgress: 1.0,
        outDy: 0.0,
        outScale: 1.0,
        outOpacity: 0.0,
        outBlur: 0.0,
        inDy: 0.0,
        inScale: 1.0,
        inOpacity: 1.0,
        inBlur: 0.0,
      );
    }
    final startMs = (index - firstChanged) * staggerStepMs;
    final widthProgress = rollingFigureWidthCurve.transform(
      ((elapsedMs - startMs) / cadence.widthMs).clamp(0.0, 1.0),
    );
    final outT = ((elapsedMs - startMs) / cadence.exitMs).clamp(0.0, 1.0);
    final outEase = Curves.easeInOutCubic.transform(outT);
    final outFadeT = ((outT - 0.22) / 0.78).clamp(0.0, 1.0);
    final outOpacity = slot.before.isEmpty
        ? 0.0
        : 1.0 - Curves.easeInOutCubic.transform(outFadeT);
    final outDy = _travel * outEase;
    final outScale = ui.lerpDouble(1.0, _exitScale, outEase)!;
    final outBlur = Curves.easeOut.transform(outT);

    final enterMs = elapsedMs - startMs - cadence.enterDelayMs;
    if (slot.after.isEmpty || enterMs <= 0) {
      return (
        before: slot.before,
        after: slot.after,
        changed: true,
        widthProgress: widthProgress,
        outDy: outDy,
        outScale: outScale,
        outOpacity: outOpacity,
        outBlur: outBlur,
        inDy: -_travel,
        inScale: _enterStartScale,
        inOpacity: 0.0,
        inBlur: 1.0,
      );
    }
    final enterSim = cadence == RollingFigureCadence.live
        ? _liveEnterSim
        : _relaxedEnterSim;
    final springX = enterSim.x(enterMs / 1000.0);
    final overshoot = math.max(0.0, springX - 1.0);
    return (
      before: slot.before,
      after: slot.after,
      changed: true,
      widthProgress: widthProgress,
      outDy: outDy,
      outScale: outScale,
      outOpacity: outOpacity,
      outBlur: outBlur,
      inDy: -_travel * (1.0 - math.min(1.0, springX)) + overshoot * 0.78,
      inScale: springX <= 1.0
          ? ui.lerpDouble(_enterStartScale, 1.0, springX)!
          : 1.0 + overshoot * 0.85,
      inOpacity: Curves.easeOut.transform(
        (enterMs / cadence.enterFadeMs).clamp(0.0, 1.0),
      ),
      inBlur:
          1.0 -
          Curves.easeOut.transform(
            (enterMs / cadence.enterBlurMs).clamp(0.0, 1.0),
          ),
    );
  }
}
