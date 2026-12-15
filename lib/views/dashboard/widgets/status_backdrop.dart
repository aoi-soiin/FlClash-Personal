import 'dart:math' as math;

import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/shapes/shapes.dart' show MaterialShapes;

import 'card.dart';
import 'current_outbound_toggle.dart';

const _decorationGrowth = 0.12;
const _decorationTurn = 2 * math.pi / 12;

/// The classic style's twelve lobed shape behind the start button, which turns
/// and takes the primary tint as the tunnel starts.
class CookieBackdrop extends StatelessWidget {
  const CookieBackdrop({
    super.key,
    required this.running,
    required this.size,
    required this.end,
    required this.top,
  });

  final bool running;
  final double size;
  final double end;
  final double top;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          end: end,
          top: top,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: running ? 1 : 0),
            duration: context.motionDuration(outboundMorphDuration),
            curve: Curves.easeOutBack,
            builder: (_, progress, _) => Transform.rotate(
              angle: _decorationTurn * progress,
              child: Transform.scale(
                scale: 1 + _decorationGrowth * progress,
                child: ShapeBadge(
                  shape: MaterialShapes.cookie12Sided,
                  color: Color.lerp(
                    colors.tone,
                    Color.alphaBlend(
                      colorScheme.primary.withValues(alpha: 0.1),
                      colors.card,
                    ),
                    progress.clamp(0, 1),
                  )!,
                  size: size,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
