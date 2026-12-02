import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fl_clash/ui/scroll_chrome.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' show GlyphIcon;
import 'package:prism_ui/prism_ui.dart';

class CompactNavigationDock extends StatelessWidget {
  const CompactNavigationDock({
    super.key,
    required this.controller,
    required this.onRight,
    required this.destinations,
    required this.selectedIndex,
    required this.expandLabel,
    required this.onSelected,
  });

  static const _edge = 21.0;
  static const _diameter = 48.0;

  final ScrollChromeController controller;
  final bool onRight;
  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final String expandLabel;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    if (destinations.isEmpty) return const SizedBox.shrink();
    final bottom = math.max(_edge, MediaQuery.paddingOf(context).bottom);
    final height = NavigationDock.heightOf(context);
    final duration = context.motionDuration(const Duration(milliseconds: 460));
    final selected = destinations[selectedIndex];
    final anchor = onRight ? Alignment.centerRight : Alignment.centerLeft;
    final colors = context.colorScheme;
    final glass = LiquidGlassScope.of(context);
    final style = LiquidGlassStyle.pill(colors);
    final dock = NavigationDock(
      destinations: destinations,
      selectedIndex: selectedIndex,
      onSelected: onSelected,
    );
    return SizedBox(
      width: double.infinity,
      height: 8 + height + bottom,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = math.max(0.0, constraints.maxWidth - 2 * _edge);
          // Match the resting Prism dock's cap so its outline meets the morph.
          final dockCap = destinations.length >= 5
              ? 398.0
              : destinations.length * 86.0 + 16;
          final fullWidth = math.min(available, dockCap);
          final diameter = math.min(_diameter, fullWidth);
          final fullMargin = (constraints.maxWidth - fullWidth) / 2;
          final button = Tooltip(
            message: expandLabel,
            child: Semantics(
              label: '${selected.label}, $expandLabel',
              button: true,
              onTap: controller.show,
              child: ExcludeSemantics(
                child: PressSurface(
                  fill: Colors.transparent,
                  shape: AppShape.circle,
                  onPressed: controller.show,
                  child: SizedBox.square(
                    dimension: diameter,
                    child: Center(
                      child: GlyphIcon(
                        selected.glyph,
                        size: 23,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          return ValueListenableBuilder<bool>(
            valueListenable: controller,
            child: dock,
            builder: (context, expanded, dock) => TweenAnimationBuilder<double>(
              tween: Tween<double>(end: expanded ? 0 : 1),
              duration: duration,
              curve: Curves.easeInOutCubic,
              child: dock,
              builder: (context, progress, dock) {
                final morphOpacity = (progress / .14).clamp(0.0, 1.0);
                final buttonOpacity = ((progress - .35) / .65).clamp(0.0, 1.0);
                final width = lerpDouble(fullWidth, diameter, progress)!;
                final paneHeight = lerpDouble(height, diameter, progress)!;
                final margin = lerpDouble(fullMargin, _edge, progress)!;
                final canSelect = expanded && progress == 0;
                final canExpand = !expanded && progress > .9;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: TickerMode(
                        enabled: morphOpacity < 1,
                        child: IgnorePointer(
                          ignoring: !canSelect,
                          child: ExcludeSemantics(
                            excluding: !canSelect,
                            child: Opacity(
                              opacity: 1 - morphOpacity,
                              child: dock,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (morphOpacity > 0)
                      Positioned(
                        left: onRight ? null : margin,
                        right: onRight ? margin : null,
                        bottom: bottom,
                        width: width,
                        height: paneHeight,
                        child: IgnorePointer(
                          ignoring: !canExpand,
                          child: ExcludeSemantics(
                            excluding: !canExpand,
                            child: Opacity(
                              opacity: morphOpacity,
                              child: _MorphSurface(
                                colors: colors,
                                glass: glass,
                                style: style,
                                child: Align(
                                  alignment: anchor,
                                  child: Opacity(
                                    opacity: buttonOpacity,
                                    child: button,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _MorphSurface extends StatelessWidget {
  const _MorphSurface({
    required this.colors,
    required this.glass,
    required this.style,
    required this.child,
  });

  final ColorScheme colors;
  final bool glass;
  final LiquidGlassStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const clipper = _CapsuleClipper();
    final contents = ClipPath(
      key: const ValueKey('capsule-morph-surface'),
      clipper: clipper,
      child: child,
    );
    return glass
        ? LiquidGlass(style: style, clipper: clipper, child: contents)
        : CustomPaint(
            painter: _CapsuleFill(
              SurfaceLevel.floatingOf(colors).colorOf(colors),
              colors.shadow,
            ),
            child: contents,
          );
  }
}

class _CapsuleClipper extends CustomClipper<Path> {
  const _CapsuleClipper();

  @override
  Path getClip(Size size) {
    final radius = size.shortestSide / 2;
    final left = Offset(radius, size.height / 2);
    final right = Offset(size.width - radius, size.height / 2);
    return Path()
      ..moveTo(left.dx, left.dy - radius)
      ..lineTo(right.dx, right.dy - radius)
      ..arcTo(
        Rect.fromCircle(center: right, radius: radius),
        -math.pi / 2,
        math.pi,
        false,
      )
      ..lineTo(left.dx, left.dy + radius)
      ..arcTo(
        Rect.fromCircle(center: left, radius: radius),
        math.pi / 2,
        math.pi,
        false,
      )
      ..close();
  }

  @override
  bool shouldReclip(_CapsuleClipper oldClipper) => false;
}

class _CapsuleFill extends CustomPainter {
  const _CapsuleFill(this.fill, this.shadow);

  final Color fill;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final path = const _CapsuleClipper().getClip(size);
    canvas.drawShadow(path, shadow.withValues(alpha: .22), 3, false);
    canvas.drawPath(path, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_CapsuleFill oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.shadow != shadow;
}
