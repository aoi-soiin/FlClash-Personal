import 'package:flutter/widgets.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/routing_map.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:prism_ui/prism_ui.dart';

import 'card.dart';

class RoutingCardBody extends StatelessWidget {
  const RoutingCardBody({
    super.key,
    required this.land,
    required this.stops,
    required this.title,
    required this.from,
    required this.via,
    required this.to,
    this.fromLabel = 'FROM',
    this.viaLabel = 'VIA',
    this.toLabel = 'TO',
    this.obscureInfo = false,
    this.privacyAction,
    required this.onTap,
  });

  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final String title;
  final String from;
  final String via;
  final String to;
  final String fromLabel;
  final String viaLabel;
  final String toLabel;
  final bool obscureInfo;
  final Widget? privacyAction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
    return DashboardCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.shuffle,
            title: title,
            chevron: onTap != null,
            trailing: [?privacyAction],
          ),
          const SizedBox(height: 4),
          RoutingMap(land: land, stops: stops),
          Row(
            children: [
              Expanded(
                child: _StopLabel(fromLabel, obscureInfo ? '*****' : from),
              ),
              GlyphIcon(AppGlyphs.chevronForward, size: 12, color: subtle),
              Expanded(
                child: _StopLabel(viaLabel, obscureInfo ? '*****' : via),
              ),
              GlyphIcon(AppGlyphs.chevronForward, size: 12, color: subtle),
              Expanded(child: _StopLabel(toLabel, obscureInfo ? '*****' : to)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StopLabel extends StatelessWidget {
  const _StopLabel(this.role, this.place);
  final String role;
  final String place;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        role,
        style: AppTextStyle.caption2
            .of(context)
            .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 3),
      Text(
        place,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.footnote.of(context),
      ),
    ],
  );
}
