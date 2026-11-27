import 'package:flutter/widgets.dart';

class OutboundInfoReveal extends StatelessWidget {
  const OutboundInfoReveal({
    super.key,
    required this.identity,
    this.enabled = true,
    required this.child,
  });

  final Object identity;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(identity),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: child,
    );
  }
}
