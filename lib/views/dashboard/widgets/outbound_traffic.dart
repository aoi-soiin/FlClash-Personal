import 'package:flutter/widgets.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/ui/traffic_wave.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:prism_ui/prism_ui.dart';

import 'card.dart';

class OutboundTrafficCard extends StatelessWidget {
  const OutboundTrafficCard({
    super.key,
    required this.samples,
    required this.total,
    required this.modeButtons,
    this.revision,
    this.running = true,
    this.suspended = false,
  });

  final List<Traffic> samples;
  final int? revision;
  final Traffic total;
  final Widget modeButtons;
  final bool running;
  final bool suspended;

  @override
  Widget build(BuildContext context) {
    final active = running && !suspended;
    final current = active && samples.isNotEmpty
        ? samples.last
        : const Traffic();
    return DashboardCard(
      padding: EdgeInsets.zero,
      semanticLabel: context.appLocalizations.outbound,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: active ? 1 : 0,
                duration: const Duration(milliseconds: 350),
                child: RepaintBoundary(
                  child: TrafficWaveChart(
                    upload: [
                      for (final sample in samples) sample.up.toDouble(),
                    ],
                    download: [
                      for (final sample in samples) sample.down.toDouble(),
                    ],
                    revision: revision,
                    active: active,
                    fadeColor: DashboardColors.of(context).card,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashboardCardHeader(
                  glyph: AppGlyphs.split,
                  title: context.appLocalizations.outbound,
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: _Rate(
                        glyph: AppGlyphs.arrowUp,
                        color: const Color(0xff34d399),
                        label: context.appLocalizations.upload,
                        speed: current.up,
                        total: total.up,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: SizedBox(
                        width: 1,
                        height: 42,
                        child: ColoredBox(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _Rate(
                        glyph: AppGlyphs.arrowDown,
                        color: const Color(0xff38bdf8),
                        label: context.appLocalizations.download,
                        speed: current.down,
                        total: total.down,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 19),
                modeButtons,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Rate extends StatelessWidget {
  const _Rate({
    required this.glyph,
    required this.color,
    required this.label,
    required this.speed,
    required this.total,
  });

  final Glyph glyph;
  final Color color;
  final String label;
  final num speed;
  final num total;

  @override
  Widget build(BuildContext context) {
    final show = speed.traffic;
    return Semantics(
      label: '$label ${show.value} ${show.unit}/s',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                GlyphIcon(glyph, color: color, size: 18),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: show.value,
                        style: DashboardText.figure(
                          context,
                          AppTextStyle.title2,
                        ),
                      ),
                      TextSpan(
                        text: ' ${show.unit}/s',
                        style: DashboardText.unit(
                          context,
                          AppTextStyle.footnote,
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '${context.appLocalizations.total} ${total.traffic.show}',
            textAlign: TextAlign.center,
            style: DashboardText.label(context),
          ),
        ],
      ),
    );
  }
}
