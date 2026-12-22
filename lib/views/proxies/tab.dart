import 'dart:async';
import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/physics.dart'
    show SpringDescription, SpringSimulation, Tolerance;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'common.dart';
import 'group_tabs.dart';

class ProxiesTabView extends ConsumerStatefulWidget {
  const ProxiesTabView({super.key, this.enableFloatingLocate = true});

  final bool enableFloatingLocate;

  static Map<String, PageStorageKey> pageListStoreMap = {};

  @override
  ConsumerState<ProxiesTabView> createState() => ProxiesTabViewState();
}

class ProxiesTabViewState extends ConsumerState<ProxiesTabView>
    with TickerProviderStateMixin {
  TabController? _tabController;
  final Map<String, ScrollController> _scrollControllers = {};
  final ValueNotifier<int> _activeIndex = ValueNotifier(0);
  int _columns = 1;

  @override
  void initState() {
    super.initState();
    ref.listenManual(proxiesTabControllerStateProvider, (prev, next) {
      if (prev == next) {
        return;
      }
      if (!stringListEquality.equals(prev?.groupNames, next.groupNames)) {
        final groupNames = next.groupNames;
        final currentGroupName = next.currentGroupName;
        final index = groupNames.indexWhere((item) => item == currentGroupName);
        _updateTabController(groupNames.length, index);
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _destroyTabController();
    _activeIndex.dispose();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  ScrollController _scrollControllerOf(String groupName) {
    return _scrollControllers.putIfAbsent(
      groupName,
      () => sheetScrollController(context),
    );
  }

  // The page of a dropped group still holds its controller until this frame
  // unmounts it.
  void _pruneScrollControllers(List<Group> groups) {
    final names = {for (final group in groups) group.name};
    final dropped = [
      for (final entry in _scrollControllers.entries)
        if (!names.contains(entry.key)) entry,
    ];
    for (final entry in dropped) {
      _scrollControllers.remove(entry.key);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => entry.value.dispose(),
      );
    }
  }

  void scrollToGroupSelected() {
    final group = currentGroup;
    final controller = _scrollControllers[group?.name];
    if (group == null || controller == null) {
      return;
    }
    final cardType = ref.read(proxiesTabStateProvider).proxyCardType;
    final rowOffset = selectedRowOffset(
      proxies: group.all,
      selectedProxyName: ref.read(selectedProxyNameProvider(group.name)),
      columns: _columns,
      rowExtent: getRowExtent(cardType),
    );
    if (rowOffset == null) {
      return;
    }
    animateScrollTo(controller, rowOffset);
  }

  Future<void> delayTestCurrentGroup() async {
    final group = currentGroup;
    if (group == null) {
      return;
    }
    await ref
        .read(proxiesActionProvider.notifier)
        .delayTestPageGroup(group.name);
  }

  Group? get currentGroup {
    return _getGroup(_tabController?.index);
  }

  Group? _getGroup(int? index) {
    final groups = ref.read(proxiesTabStateProvider).groups;
    if (index == null || index < 0 || index >= groups.length) {
      return null;
    }
    return groups[index];
  }

  void _tabControllerListener([int? index]) {
    final group = _getGroup(index ?? _tabController?.index);
    if (group == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref
          .read(proxiesActionProvider.notifier)
          .updateCurrentGroupName(group.name);
    });
  }

  void _handleTabAnimation() {
    final controller = _tabController;
    if (controller == null) {
      return;
    }
    final next = controller.indexIsChanging
        ? controller.index
        : controller.animation!.value.round();
    if (next != _activeIndex.value) {
      _activeIndex.value = next;
    }
  }

  void _destroyTabController() {
    _tabController?.animation?.removeListener(_handleTabAnimation);
    _tabController?.removeListener(_tabControllerListener);
    _tabController?.dispose();
    _tabController = null;
  }

  // An empty group list keeps the previous controller: the outgoing tab bar
  // still drives it while the empty state animates in.
  void _updateTabController(int length, int index) {
    if (length == 0) {
      return;
    }
    _destroyTabController();
    final realIndex = index == -1 ? 0 : index;
    final controller = TabController(
      length: length,
      initialIndex: realIndex,
      vsync: this,
    );
    _tabController = controller;
    _activeIndex.value = realIndex;
    _tabControllerListener(realIndex);
    controller.addListener(_tabControllerListener);
    controller.animation!.addListener(_handleTabAnimation);
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    ref.watch(themeSettingProvider.select((state) => state.textScale));
    final groups = ref.watch(
      proxiesTabStateProvider.select((state) => state.groups),
    );
    final cardType = ref.watch(
      proxiesTabStateProvider.select((state) => state.proxyCardType),
    );
    final proxiesLayout = ref.watch(
      proxiesStyleSettingProvider.select((state) => state.layout),
    );
    final isSearching = ref.watch(
      queryProvider(
        QueryTag.proxies,
      ).select((query) => SearchQuery(query).isNotEmpty),
    );
    _pruneScrollControllers(groups);
    final controller = _tabController;
    return NullStatusSwitcher(
      isEmpty: groups.isEmpty || controller == null,
      isSearching: isSearching,
      nullStatus: NullStatus(
        illustration: NullStatusIllustration.proxies,
        label: appLocalizations.nullTip(appLocalizations.proxies),
      ),
      child: controller == null
          ? const SizedBox.shrink()
          : AppBarClearance(
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.only(
                      top: context.contentTopPadding - context.appBarInset,
                      bottom: 16,
                    ),
                    child: GroupTabs(controller: controller, groups: groups),
                  ),
                  Expanded(
                    child: WidthBuilder(
                      builder: (_, width) {
                        final columns = getProxiesColumns(
                          max(width - 32, 0),
                          proxiesLayout,
                        );
                        _columns = columns;
                        final tabBarView = TabBarView(
                          controller: controller,
                          children: [
                            for (final group in groups)
                              ProxyGroupView(
                                key: ValueKey(group.name),
                                controller: _scrollControllerOf(group.name),
                                group: group,
                                columns: columns,
                                cardType: cardType,
                              ),
                          ],
                        );
                        if (!widget.enableFloatingLocate ||
                            !ViewScope.isMobileOf(context)) {
                          return tabBarView;
                        }
                        final bottomInset = context.bottomInset;
                        return Stack(
                          children: [
                            tabBarView,
                            PositionedDirectional(
                              end: context.listInsets.margin,
                              bottom: 16 + bottomInset,
                              child: _SmartLocateOverlay(
                                activeIndex: _activeIndex,
                                groups: groups,
                                controllerOf: _scrollControllerOf,
                                columns: columns,
                                cardType: cardType,
                                bottomInset: bottomInset,
                                onPressed: scrollToGroupSelected,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class ProxyGroupView extends ConsumerWidget {
  final Group group;
  final ScrollController controller;
  final int columns;
  final ProxyCardType cardType;

  const ProxyGroupView({
    super.key,
    required this.group,
    required this.controller,
    required this.columns,
    required this.cardType,
  });

  PageStorageKey _getPageStorageKey(WidgetRef ref) {
    final profile = ref.read(currentProfileProvider);
    final key =
        '${profile?.id}_${ScrollPositionCacheKey.proxiesTabList.name}_${group.name}';
    return ProxiesTabView.pageListStoreMap.updateCacheValue(
      key,
      () => PageStorageKey(key),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proxies = group.all;
    final mobile = ViewScope.isMobileOf(context);
    final busy =
        mobile &&
        ref.watch(
          delayTestingGroupsProvider.select(
            (busy) => busy.contains(group.name),
          ),
        );
    return Scrollbar(
      controller: controller,
      thumbVisibility: true,
      child: ArrivalCacheExtentBuilder(
        builder: (cacheExtent) => RefreshScrollView(
          glyph: AppGlyphs.bolt,
          label: context.appLocalizations.delayTest,
          refreshingLabel: context.appLocalizations.testingDelay,
          refreshing: busy,
          onRefresh: mobile
              ? () {
                  HapticFeedback.selectionClick();
                  return ref
                      .read(proxiesActionProvider.notifier)
                      .delayTestPageGroup(group.name);
                }
              : null,
          semanticChildCount: proxies.length,
          key: _getPageStorageKey(ref),
          controller: controller,
          scrollCacheExtent: cacheExtent,
          padding: context.listInsets.page(bottom: 16 + context.bottomInset),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: proxyGridSpacing,
              crossAxisSpacing: 8,
              mainAxisExtent: getItemHeight(cardType),
            ),
            itemCount: proxies.length,
            addAutomaticKeepAlives: false,
            findChildIndexCallback: proxyIndexFinder(proxies),
            itemBuilder: (_, index) {
              final proxy = proxies[index];
              return MemoBuilder(
                key: ValueKey(proxy.name),
                inputs: [
                  proxy,
                  group.name,
                  group.type,
                  group.testUrl,
                  cardType,
                ],
                builder: (_) => ProxyCard(
                  testUrl: group.testUrl,
                  groupType: group.type,
                  type: cardType,
                  proxy: proxy,
                  groupName: group.name,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

final _locateRevealSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 340),
  bounce: 0.24,
);
final _locateHideSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 280),
);
const _locateTolerance = Tolerance(distance: 0.006, velocity: 0.05);

typedef _LocatePose = ({double scale, double dy, double opacity});

class _SmartLocateOverlay extends StatelessWidget {
  const _SmartLocateOverlay({
    required this.activeIndex,
    required this.groups,
    required this.controllerOf,
    required this.columns,
    required this.cardType,
    required this.bottomInset,
    required this.onPressed,
  });

  final ValueNotifier<int> activeIndex;
  final List<Group> groups;
  final ScrollController Function(String groupName) controllerOf;
  final int columns;
  final ProxyCardType cardType;
  final double bottomInset;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: activeIndex,
      builder: (_, index, _) {
        if (index < 0 || index >= groups.length) {
          return const SizedBox.shrink();
        }
        final group = groups[index];
        return _SmartLocateButton(
          group: group,
          controller: controllerOf(group.name),
          columns: columns,
          cardType: cardType,
          bottomInset: bottomInset,
          onPressed: onPressed,
        );
      },
    );
  }
}

class _SmartLocateButton extends ConsumerStatefulWidget {
  const _SmartLocateButton({
    required this.group,
    required this.controller,
    required this.columns,
    required this.cardType,
    required this.bottomInset,
    required this.onPressed,
  });

  final Group group;
  final ScrollController controller;
  final int columns;
  final ProxyCardType cardType;
  final double bottomInset;
  final VoidCallback onPressed;

  @override
  ConsumerState<_SmartLocateButton> createState() => _SmartLocateButtonState();
}

class _SmartLocateButtonState extends ConsumerState<_SmartLocateButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _step = AnimationController.unbounded(
    vsync: this,
    value: 1.0,
  );
  late final _LocateOpacityAnimation _opacity = _LocateOpacityAnimation(
    parent: _step,
    opacityOf: () => _pose().opacity,
  );
  bool _visible = false;
  _LocatePose _from = (scale: 0.72, dy: 12.0, opacity: 0.0);
  String? _selectedName;
  bool _postFrameScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncVisibility);
    _step.addStatusListener(_handleAnimationStatus);
    _scheduleSync();
  }

  @override
  void didUpdateWidget(_SmartLocateButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncVisibility);
      widget.controller.addListener(_syncVisibility);
      _scheduleSync();
    } else if (oldWidget.group != widget.group ||
        oldWidget.columns != widget.columns ||
        oldWidget.cardType != widget.cardType ||
        oldWidget.bottomInset != widget.bottomInset) {
      _scheduleSync();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncVisibility);
    _step.removeStatusListener(_handleAnimationStatus);
    _step.dispose();
    super.dispose();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (!status.isAnimating && !_visible && mounted) {
      setState(() {});
    }
  }

  void _scheduleSync() {
    if (_postFrameScheduled) {
      return;
    }
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (mounted) {
        _syncVisibility();
      }
    });
  }

  bool _shouldShow() {
    final controller = widget.controller;
    if (controller.positions.length != 1) {
      return false;
    }
    final position = controller.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      return false;
    }
    final rowExtent = getRowExtent(widget.cardType);
    final rowTop = selectedRowOffset(
      proxies: widget.group.all,
      selectedProxyName: _selectedName,
      columns: widget.columns,
      rowExtent: rowExtent,
    );
    if (rowTop == null) {
      return false;
    }
    final rowBottom = rowTop + getItemHeight(widget.cardType);
    final visibleTop = position.pixels + 8;
    final visibleBottom =
        position.pixels +
        max(0.0, position.viewportDimension - widget.bottomInset) -
        8;
    final isSelectedVisible = rowBottom > visibleTop && rowTop < visibleBottom;
    return !isSelectedVisible;
  }

  void _syncVisibility() {
    if (!mounted) {
      return;
    }
    final next = _shouldShow();
    if (next == _visible) {
      return;
    }
    _from = _pose();
    setState(() => _visible = next);
    if (context.disableAnimations) {
      _step.value = 1.0;
      return;
    }
    _step.value = 0.0;
    _step.animateWith(
      SpringSimulation(
        next ? _locateRevealSpring : _locateHideSpring,
        0.0,
        1.0,
        0.0,
        tolerance: _locateTolerance,
      ),
    );
  }

  _LocatePose _pose() {
    final raw = _step.value;
    final p = raw.clamp(0.0, 1.0);
    if (!_visible) {
      final t = Curves.easeOutCubic.transform(p);
      return (
        scale: lerpDouble(_from.scale, 0.72, t)!,
        dy: lerpDouble(_from.dy, 12.0, t)!,
        opacity: lerpDouble(_from.opacity, 0.0, t)!,
      );
    }
    final overshoot = (raw - 1.0).clamp(0.0, 0.14);
    return (
      scale: lerpDouble(_from.scale, 1.0, p)! + (1 - _from.scale) * overshoot,
      dy: lerpDouble(_from.dy, 0.0, p)! - overshoot * 12.0,
      opacity: lerpDouble(_from.opacity, 1.0, (p / 0.65).clamp(0.0, 1.0))!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedName = ref.watch(
      selectedProxyNameProvider(widget.group.name),
    );
    if (selectedName != _selectedName) {
      _selectedName = selectedName;
      _scheduleSync();
    }
    if (!_visible && !_step.isAnimating) {
      return const SizedBox.shrink();
    }
    final glass = LiquidGlassScope.of(context);
    final colorScheme = context.colorScheme;
    final button = TonalButtonTheme(
      glass: glass,
      size: TonalButtonSize.bar,
      child: ElasticPress(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: AppShape.full,
            shadows: glass ? null : _floatingLocateShadows(colorScheme),
          ),
          child: IconButton(
            tooltip: context.appLocalizations.scrollToSelected,
            onPressed: () {
              unawaited(HapticFeedback.selectionClick());
              widget.onPressed();
            },
            icon: const GlyphIcon(AppGlyphs.locate),
          ),
        ),
      ),
    );
    return IgnorePointer(
      ignoring: !_visible,
      child: ExcludeSemantics(
        excluding: !_visible,
        child: AnimatedBuilder(
          animation: _step,
          child: button,
          builder: (_, child) {
            final pose = _pose();
            return Transform.translate(
              offset: Offset(0, pose.dy),
              child: Transform.scale(
                scale: pose.scale,
                child: LiquidGlassFade(
                  opacity: _opacity,
                  child: TickerMode(
                    enabled: pose.opacity > 0.005,
                    child: child!,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

List<BoxShadow> _floatingLocateShadows(ColorScheme colorScheme) {
  final strength = colorScheme.brightness == Brightness.dark ? 2.5 : 1.0;
  return [
    BoxShadow(
      color: colorScheme.shadow.withValues(alpha: 0.10 * strength),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
    BoxShadow(
      color: colorScheme.shadow.withValues(alpha: 0.05 * strength),
      blurRadius: 3,
      offset: const Offset(0, 1),
    ),
  ];
}

class _LocateOpacityAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _LocateOpacityAnimation({required this.parent, required this.opacityOf});

  @override
  final Animation<double> parent;
  final double Function() opacityOf;

  @override
  double get value => opacityOf();
}
