part of 'profile_quick_actions.dart';

class _ProfileQuickActionRoute extends PopupRoute<VoidCallback?> {
  _ProfileQuickActionRoute({
    required this.cardRect,
    required this.items,
    required this.preview,
  });

  final Rect cardRect;
  final List<PopupMenuItem> items;
  final Widget preview;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _ProfileQuickActionOverlay(
      cardRect: cardRect,
      items: items,
      preview: preview,
      onComplete: (action) {
        if (isCurrent) {
          navigator?.pop(action);
        }
      },
    );
  }
}

class _ProfileQuickActionOverlay extends StatefulWidget {
  const _ProfileQuickActionOverlay({
    required this.cardRect,
    required this.items,
    required this.preview,
    required this.onComplete,
  });

  final Rect cardRect;
  final List<PopupMenuItem> items;
  final Widget preview;
  final ValueChanged<VoidCallback?> onComplete;

  @override
  State<_ProfileQuickActionOverlay> createState() =>
      _ProfileQuickActionOverlayState();
}

class _ProfileQuickActionOverlayState extends State<_ProfileQuickActionOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _lift = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final AnimationController _capsule = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final _CapsuleOpacityAnimation _capsuleOpacity =
      _CapsuleOpacityAnimation(
        parent: _capsule,
        opacityOf: () => _capsule.value.clamp(0.0, 1.0),
      );
  late final AnimationController _divider = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _dividerTimer;
  bool _open = true;
  bool _closing = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (context.disableAnimations) {
      _lift.value = 1;
      _capsule.value = 1;
      _divider.value = 1;
      return;
    }
    _lift.animateWith(
      SpringSimulation(_liftSpring, 0, 1, 0, tolerance: _springTolerance),
    );
    _capsule.animateWith(
      SpringSimulation(_popSpring, 0, 1, 0, tolerance: _springTolerance),
    );
    _dividerTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _open) {
        unawaited(_divider.forward());
      }
    });
  }

  @override
  void dispose() {
    _dividerTimer?.cancel();
    _lift.dispose();
    _capsule.dispose();
    _divider.dispose();
    super.dispose();
  }

  Future<void> _dismiss([VoidCallback? action]) async {
    if (_closing) {
      return;
    }
    _closing = true;
    _dividerTimer?.cancel();
    if (action != null) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() => _open = false);
    if (context.disableAnimations) {
      widget.onComplete(action);
      return;
    }
    unawaited(
      _divider.animateTo(0, duration: const Duration(milliseconds: 90)),
    );
    unawaited(
      _capsule.animateTo(
        0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutQuad,
      ),
    );
    await _lift.animateWith(
      SpringSimulation(
        _settleSpring,
        _lift.value,
        0,
        _lift.velocity,
        tolerance: _springTolerance,
      ),
    );
    if (mounted) {
      widget.onComplete(action);
    }
  }

  double _capsuleWidth(int primaryCount, int dangerCount) {
    final total = primaryCount + dangerCount;
    final hasDivider = primaryCount > 0 && dangerCount > 0;
    final gaps =
        math.max(0, primaryCount - 1) * _capsuleButtonGap +
        math.max(0, dangerCount - 1) * _capsuleButtonGap;
    final divider = hasDivider ? _dividerWidth + _dividerGap * 2 : 0.0;
    return _capsuleHorizontalPadding * 2 +
        total * _capsuleButtonSize +
        gaps +
        divider;
  }

  Widget _buildBackdrop(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final tint = dark ? colorScheme.scrim : colorScheme.surface;
    final maxAlpha = dark ? 0.48 : 0.42;
    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _dismiss,
        child: AnimatedBuilder(
          animation: _lift,
          builder: (_, _) {
            final t = _lift.value.clamp(0.0, 1.0);
            final sigma = _maxBlurSigma * t;
            final veil = ColoredBox(
              color: tint.withValues(alpha: maxAlpha * t),
            );
            if (sigma <= 0.05) {
              return veil;
            }
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: veil,
            );
          },
        ),
      ),
    );
  }

  Widget _buildLiftedCard(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final radius = AppCorner.xl.ap(context);
    final shape = AppShape.all(radius);
    return Positioned.fromRect(
      rect: widget.cardRect,
      child: AnimatedBuilder(
        animation: _lift,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _dismiss,
          child: IgnorePointer(child: widget.preview),
        ),
        builder: (_, child) {
          final t = _lift.value;
          final clamped = t.clamp(0.0, 1.0);
          return Transform.scale(
            scale: 1.0 + 0.035 * t,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: context.raisedSurfaceLevel.colorOf(colorScheme),
                shape: shape.copyWith(
                  side: BorderSide(
                    color: (dark ? colorScheme.onSurface : colorScheme.shadow)
                        .withValues(alpha: (dark ? 0.10 : 0.06) * clamped),
                    width: 0.5,
                  ),
                ),
                shadows: _liftedCardShadows(colorScheme, clamped),
              ),
              child: ClipRSuperellipse(
                borderRadius: AppRadius.all(radius),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCapsule(BuildContext context, Size screen, EdgeInsets safe) {
    final primary = [
      for (final item in widget.items)
        if (!item.danger) item,
    ];
    final destructive = [
      for (final item in widget.items)
        if (item.danger) item,
    ];
    final width = _capsuleWidth(primary.length, destructive.length);
    final aboveTop = widget.cardRect.top - _capsuleGapFromCard - _capsuleHeight;
    final placeAbove = aboveTop >= safe.top + 12.0;
    final top = placeAbove
        ? aboveTop
        : math.min(
            widget.cardRect.bottom + _capsuleGapFromCard,
            screen.height - safe.bottom - _capsuleHeight - 12.0,
          );
    final minLeft = safe.left + _capsuleEdgeMargin;
    final maxLeft = math.max(
      minLeft,
      screen.width - safe.right - _capsuleEdgeMargin - width,
    );
    final left = (widget.cardRect.center.dx - width / 2).clamp(
      minLeft,
      maxLeft,
    );
    final colorScheme = context.colorScheme;
    final glass = LiquidGlassScope.of(context);
    final inner = SizedBox(
      height: _capsuleHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _capsuleHorizontalPadding,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: _buildCapsuleChildren(context, primary, destructive),
        ),
      ),
    );
    final capsule = glass
        ? LiquidGlass(
            style: LiquidGlassStyle.editMenu(colorScheme),
            borderRadius: AppRadius.all(_capsuleHeight / 2),
            steadyFrost: true,
            shadows: dockShadows(colorScheme),
            child: inner,
          )
        : DecoratedBox(
            decoration: ShapeDecoration(
              color: SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme),
              shape: AppShape.full,
              shadows: dockShadows(colorScheme),
            ),
            child: inner,
          );
    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        ignoring: !_open,
        child: AnimatedBuilder(
          animation: _capsule,
          child: capsule,
          builder: (_, child) {
            final p = _capsule.value;
            final s = 0.7 + 0.3 * p;
            final shift = (placeAbove ? 8.0 : -8.0) * (1 - p);
            return Transform.translate(
              offset: Offset(0, shift),
              child: Transform.scale(
                scale: s,
                alignment: placeAbove
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                child: LiquidGlassFade(opacity: _capsuleOpacity, child: child),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildCapsuleChildren(
    BuildContext context,
    List<PopupMenuItem> primary,
    List<PopupMenuItem> destructive,
  ) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final children = <Widget>[];
    var order = 0;
    void addGroup(List<PopupMenuItem> group) {
      for (var i = 0; i < group.length; i++) {
        if (i > 0) {
          children.add(const SizedBox(width: _capsuleButtonGap));
        }
        children.add(
          _CapsuleActionButton(
            index: order++,
            open: _open,
            item: group[i],
            onSelect: _dismiss,
          ),
        );
      }
    }

    addGroup(primary);
    if (primary.isNotEmpty && destructive.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _dividerGap),
          child: FadeTransition(
            opacity: _divider,
            child: SizedBox(
              width: _dividerWidth,
              height: 22,
              child: ColoredBox(
                color: colorScheme.onSurface.withValues(
                  alpha: dark ? 0.18 : 0.14,
                ),
              ),
            ),
          ),
        ),
      );
    }
    addGroup(destructive);
    return children;
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_dismiss());
        }
      },
      child: Stack(
        children: [
          Positioned.fill(child: _buildBackdrop(context)),
          _buildLiftedCard(context),
          _buildCapsule(context, screen, safe),
        ],
      ),
    );
  }
}

class _CapsuleActionButton extends StatefulWidget {
  const _CapsuleActionButton({
    required this.index,
    required this.open,
    required this.item,
    required this.onSelect,
  });

  final int index;
  final bool open;
  final PopupMenuItem item;
  final Future<void> Function([VoidCallback? action]) onSelect;

  @override
  State<_CapsuleActionButton> createState() => _CapsuleActionButtonState();
}

class _CapsuleActionButtonState extends State<_CapsuleActionButton>
    with TickerProviderStateMixin {
  late final AnimationController _show = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final AnimationController _highlight = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  Timer? _delayTimer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (context.disableAnimations) {
      _show.value = widget.open ? 1 : 0;
      return;
    }
    _delayTimer = Timer(Duration(milliseconds: 55 + widget.index * 45), () {
      if (mounted && widget.open) {
        _show.animateWith(
          SpringSimulation(_popSpring, 0, 1, 0, tolerance: _springTolerance),
        );
      }
    });
  }

  @override
  void didUpdateWidget(_CapsuleActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open && !widget.open) {
      _delayTimer?.cancel();
      if (context.disableAnimations) {
        _show.value = 0;
      } else {
        unawaited(
          _show.animateTo(
            0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutQuad,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _show.dispose();
    _highlight.dispose();
    super.dispose();
  }

  void _setHeld(bool held) {
    final target = held ? 1.0 : 0.0;
    if (context.disableAnimations) {
      _highlight.value = target;
      return;
    }
    _highlight.animateWith(
      SpringSimulation(
        _tapSpring,
        _highlight.value,
        target,
        _highlight.velocity,
        tolerance: _springTolerance,
      ),
    );
  }

  List<PopupMenuItem> _wrapSubItems(List<PopupMenuItem> items) {
    return [
      for (final item in items)
        PopupMenuItem(
          glyph: item.glyph,
          label: item.label,
          danger: item.danger,
          checked: item.checked,
          section: item.section,
          onPressed: item.onPressed == null
              ? null
              : () => unawaited(widget.onSelect(item.onPressed)),
        ),
    ];
  }

  Widget _buildTarget(BuildContext context, VoidCallback? onTap) {
    final item = widget.item;
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final foreground = item.danger ? colorScheme.error : colorScheme.onSurface;
    return Semantics(
      button: true,
      label: item.label,
      child: Tooltip(
        message: item.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setHeld(true),
          onTapUp: (_) => _setHeld(false),
          onTapCancel: () => _setHeld(false),
          onTap: onTap,
          child: SizedBox.square(
            dimension: _capsuleButtonSize,
            child: AnimatedBuilder(
              animation: _highlight,
              child: Center(
                child: GlyphIcon(
                  item.glyph ?? Glyphs.more,
                  size: 22,
                  color: foreground,
                ),
              ),
              builder: (_, child) {
                final h = _highlight.value.clamp(0.0, 1.0);
                return Transform.scale(
                  scale: 1.0 - 0.08 * h,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (h > 0.005)
                        SizedBox.square(
                          dimension: 38,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: colorScheme.onSurface.withValues(
                                alpha: (dark ? 0.16 : 0.10) * h,
                              ),
                              shape: AppShape.full,
                            ),
                          ),
                        ),
                      child!,
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final target = item.subItems.isNotEmpty
        ? PopupAnchor(
            targetBuilder: (open) => _buildTarget(context, () {
              unawaited(HapticFeedback.selectionClick());
              open();
            }),
            popupBuilder: (_) => PopupMenu(items: _wrapSubItems(item.subItems)),
          )
        : _buildTarget(
            context,
            item.onPressed == null
                ? null
                : () => unawaited(widget.onSelect(item.onPressed)),
          );
    return AnimatedBuilder(
      animation: _show,
      child: target,
      builder: (_, child) {
        final v = _show.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.3 + 0.7 * v, child: child),
        );
      },
    );
  }
}

List<BoxShadow> _liftedCardShadows(ColorScheme colorScheme, double t) {
  if (t <= 0.005) {
    return const [];
  }
  final dark = colorScheme.brightness == Brightness.dark;
  return [
    BoxShadow(
      color: colorScheme.shadow.withValues(alpha: (dark ? 0.36 : 0.16) * t),
      blurRadius: 22,
      offset: const Offset(0, 14),
    ),
    BoxShadow(
      color: colorScheme.shadow.withValues(alpha: (dark ? 0.20 : 0.08) * t),
      blurRadius: 3,
      offset: const Offset(0, 1),
    ),
  ];
}

class _CapsuleOpacityAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _CapsuleOpacityAnimation({required this.parent, required this.opacityOf});

  @override
  final Animation<double> parent;
  final double Function() opacityOf;

  @override
  double get value => opacityOf();
}
