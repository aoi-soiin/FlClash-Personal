import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'outbound_traffic.dart';

Glyph outboundModeGlyphOf(Mode mode) => switch (mode) {
  Mode.rule => AppGlyphs.rules,
  Mode.global => AppGlyphs.proxies,
  Mode.direct => AppGlyphs.target,
};

bool _hasNoProfile(WidgetRef ref) =>
    ref.watch(currentProfileProvider.select((profile) => profile == null));

/// With no profile there are no rules or proxies, so every mode goes direct.
class _NoProfileNote extends StatelessWidget {
  const _NoProfileNote({required this.style, required this.maxLines});

  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        context.appLocalizations.noProfileDirect,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: context.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

void changeOutboundMode(WidgetRef ref, Mode mode) {
  if (ref.read(patchClashConfigProvider).mode == mode) return;
  ref.read(setupActionProvider.notifier).changeMode(mode);
}

class OutboundModeCard extends StatelessWidget {
  const OutboundModeCard({super.key, @visibleForTesting this.useTrafficLayout});

  final bool? useTrafficLayout;

  @override
  Widget build(BuildContext context) {
    final traffic =
        useTrafficLayout ??
        (system.isAndroid ||
            const bool.fromEnvironment('ANDROID_DASHBOARD_PREVIEW'));
    if (traffic) {
      return const _OutboundTrafficModeCard(
        modeButtons: _AndroidOutboundModeSlider(),
      );
    }
    return const _StandardOutboundModeCard();
  }
}

class _OutboundTrafficModeCard extends ConsumerWidget {
  const _OutboundTrafficModeCard({required this.modeButtons});

  final Widget modeButtons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final traffics = ref.watch(trafficsProvider);
    return OutboundTrafficCard(
      samples: traffics.list,
      revision: traffics.revision,
      total: ref.watch(totalTrafficProvider),
      running: ref.watch(isStartProvider),
      suspended: ref.watch(servicePausedProvider),
      modeButtons: modeButtons,
    );
  }
}

class _AndroidOutboundModeSlider extends ConsumerWidget {
  const _AndroidOutboundModeSlider();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final glass = LiquidGlassScope.of(context);
    final dark = context.colorScheme.brightness == Brightness.dark;
    final tone = DashboardColors.of(context).tone;
    final trackAlpha = glass ? (dark ? 0.50 : 0.60) : (dark ? 0.72 : 0.78);
    return GlassSegmentedSlider<Mode>(
      value: mode,
      trackColor: tone.withValues(alpha: trackAlpha),
      options: [
        for (final item in Mode.values)
          GlassSegmentedOption(
            value: item,
            label: item.label,
            glyph: outboundModeGlyphOf(item),
          ),
      ],
      onChanged: (next) => changeOutboundMode(ref, next),
    );
  }
}

class _StandardOutboundModeCard extends ConsumerWidget {
  const _StandardOutboundModeCard();

  static const _outer = 26.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final tone = DashboardColors.of(context).tone;
    final style = AppTextStyle.footnote.of(context, emphasized: true);
    final noProfile = _hasNoProfile(ref);
    return DashboardCard(
      semanticLabel: context.appLocalizations.outbound,
      child: Column(
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.split,
            title: context.appLocalizations.outbound,
          ),
          const SizedBox(height: 12),
          if (noProfile)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: _NoProfileNote(
                style: AppTextStyle.body.of(context),
                maxLines: 2,
              ),
            )
          else
            ConnectedButtonGroup(
              children: [
                for (final (index, item) in Mode.values.indexed)
                  Expanded(
                    child: ConnectedButton(
                      selected: item == mode,
                      first: index == 0,
                      last: index == Mode.values.length - 1,
                      outer: _outer,
                      inner: 12,
                      background: tone,
                      semanticLabel: item.label,
                      onTap: () => changeOutboundMode(ref, item),
                      builder: (foreground) => SizedBox(
                        height: 52,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 2,
                          children: [
                            GlyphIcon(
                              outboundModeGlyphOf(item),
                              size: 18,
                              color: foreground,
                            ),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style.copyWith(color: foreground),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The desktop control row's mode switch; its buttons sit as far in from the
/// card's ends as from its edges so their corners stay concentric.
class OutboundModeBar extends ConsumerWidget {
  const OutboundModeBar({super.key});

  static const _inset = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final appLocalizations = context.appLocalizations;
    final outer = dashboardCardRadius(density) - _inset;
    final style = AppTextStyle.subheadline.of(context, emphasized: true);
    final noProfile = _hasNoProfile(ref);
    return DashboardCard(
      semanticLabel: appLocalizations.outbound,
      padding: EdgeInsetsDirectional.fromSTEB(
        dashboardCardPadding(density).left,
        _inset,
        _inset,
        _inset,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 16,
          children: [
            GlyphIcon(
              AppGlyphs.split,
              size: 18,
              color: context.colorScheme.onSurfaceVariant,
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 4),
              child: Text(
                appLocalizations.outbound,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.cardTitle(context),
              ),
            ),
            Expanded(
              child: noProfile
                  ? _NoProfileNote(
                      style: AppTextStyle.subheadline.of(context),
                      maxLines: 1,
                    )
                  : ConnectedButtonGroup(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, item) in Mode.values.indexed)
                          Expanded(
                            child: ConnectedButton(
                              selected: item == mode,
                              first: index == 0,
                              last: index == Mode.values.length - 1,
                              outer: outer,
                              inner: 10,
                              background: DashboardColors.of(context).tone,
                              semanticLabel: item.label,
                              onTap: () => changeOutboundMode(ref, item),
                              builder: (foreground) => Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                spacing: 6,
                                children: [
                                  GlyphIcon(
                                    outboundModeGlyphOf(item),
                                    size: 18,
                                    color: foreground,
                                  ),
                                  Flexible(
                                    child: Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: style.copyWith(color: foreground),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
