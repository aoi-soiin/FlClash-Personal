import 'package:flutter/widgets.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/routing/geography.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/routing_map.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RoutingDetailView extends ConsumerWidget {
  const RoutingDetailView({
    super.key,
    required this.connection,
    required this.direct,
    required this.from,
    required this.via,
    required this.to,
    required this.land,
    required this.stops,
    required this.node,
    this.globe = false,
  });
  final TrackerInfo connection;
  final IpInfo? direct;
  final RouteCountry? from;
  final RouteCountry? via;
  final RouteCountry? to;
  final List<List<Offset>> land;
  final List<RouteMapPoint?> stops;
  final String node;
  final bool globe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.appLocalizations;
    final language = Localizations.localeOf(context).languageCode;
    final hideIp = ref.watch(
      appSettingProvider.select((value) => value.hideIp),
    );
    final m = connection.metadata;
    String value(String? text) =>
        text == null || text.isEmpty ? l10n.unknown : text;
    DetailRow row(String title, String? text, {bool ip = false}) =>
        DetailRow.text(
          title: title,
          value: ip && hideIp && text != null && text.isNotEmpty
              ? '*****'
              : value(text),
        );
    return Scaffold(
      title: l10n.routeBoard,
      body: ListView(
        controller: sheetScrollController(context),
        padding: EdgeInsets.fromLTRB(
          16,
          context.contentTopPadding,
          16,
          24 + context.bottomInset,
        ),
        children: [
          Card(
            inert: true,
            shape: AppShape.xl,
            padding: const EdgeInsets.all(16),
            child: RoutingMap(
              land: land,
              stops: stops,
              height: globe ? 228 : 170,
              globe: globe,
              interactiveGlobe: true,
              horizonGlobe: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              l10n.routeEstimateNotice,
              style: AppTextStyle.footnote.of(context),
            ),
          ),
          generateSection(
            title: 'FROM',
            items: [
              row(l10n.routeLocalExit, direct?.ip, ip: true),
              row(l10n.routeSourceAddress, m.sourceIP, ip: true),
              row(l10n.routeRegion, from?.label(language)),
              row(l10n.routeCarrier, m.sourceIPASN),
            ],
          ),
          generateSection(
            title: 'VIA',
            items: [
              row(l10n.routeNode, node),
              row(l10n.routeChain, connection.chains.reversed.join(' → ')),
              row(l10n.routeNodeEstimate, via?.label(language)),
            ],
          ),
          generateSection(
            title: 'TO',
            items: [
              row(l10n.routeDomain, m.host),
              row(l10n.routeDestinationAddress, m.destinationIP, ip: true),
              row(l10n.routeRegion, to?.label(language)),
              row(l10n.routeProtocol, m.network.toUpperCase()),
              row(
                l10n.routeProcess,
                m.process.isNotEmpty ? m.process : m.processPath,
              ),
              row(
                l10n.routeRule,
                [
                  connection.rule,
                  connection.rulePayload,
                ].where((part) => part.isNotEmpty).join(' · '),
              ),
              row(l10n.upload, connection.upload.traffic.show),
              row(l10n.download, connection.download.traffic.show),
              row(
                l10n.routeEstablished,
                connection.start.toLocal().toString().split('.').first,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
