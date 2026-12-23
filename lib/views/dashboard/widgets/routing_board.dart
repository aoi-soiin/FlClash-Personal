import 'package:flutter/widgets.dart';
import 'dart:async';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/service_probe.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/routing/connection_selection.dart';
import 'package:fl_clash/features/routing/geography.dart';
import 'package:fl_clash/features/routing/local_countries.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/routing_map.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/viewport_visibility.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'routing_card_body.dart';
import 'routing_detail.dart';

class RoutingBoardCard extends ConsumerStatefulWidget {
  const RoutingBoardCard({
    super.key,
    this.connectionsReader,
    this.countryReader,
  });
  final Future<Map<String, List<String>>> Function(List<String>)? countryReader;
  final Future<List<TrackerInfo>> Function()? connectionsReader;

  @override
  ConsumerState<RoutingBoardCard> createState() => _RoutingBoardCardState();
}

class _RoutingBoardCardState extends ConsumerState<RoutingBoardCard>
    with
        WidgetsBindingObserver,
        ActivePollingMixin<RoutingBoardCard>,
        ConnectionCountersMixin<RoutingBoardCard> {
  final _selector = RoutingConnectionSelector();
  late final LocalRouteCountries _countries;
  Map<String, List<String>> _ipCountries = const {};
  late final OutboundIpProbe _directProbe;
  var _watchingDirect = false;
  var _detailsOpen = false;
  var _showGlobe = false;
  RoutingGeography? _geography;
  TrackerInfo? _connection;
  var _visible = false;
  var _failed = false;
  var _disposing = false;
  int _request = 0;
  int _countryEpoch = 0;
  bool _countryPending = false;

  @override
  Duration get pollInterval => const Duration(seconds: 3);

  @override
  bool get showsConnectionTraffic =>
      !_disposing &&
      mounted &&
      _visible &&
      !_detailsOpen &&
      ref.read(isStartProvider) &&
      !ref.read(servicePausedProvider);

  @override
  bool get canPoll =>
      super.canPoll &&
      _visible &&
      !_detailsOpen &&
      ref.read(isStartProvider) &&
      !ref.read(servicePausedProvider) &&
      ref.read(coreStatusProvider) == CoreStatus.connected;

  @override
  void initState() {
    super.initState();
    _directProbe = ref.read(outboundIpProbeProvider.notifier);
    _countries = LocalRouteCountries(
      () async => '${await appPath.homeDirPath}/$MMDB',
    );
    RoutingGeography.load()
        .then((geography) {
          if (mounted) setState(() => _geography = geography);
        })
        .catchError((Object _) {});
    ref.listenManual(coreStatusProvider, (_, _) => _reset());
    ref.listenManual(isStartProvider, (_, _) => _reset());
    ref.listenManual(servicePausedProvider, (_, _) => _reset());
    ref.listenManual(currentProfileIdProvider, (_, _) => _reset());
    ref.listenManual(
      routeTrackerProvider.select(
        (value) => (value.coreEpoch, value.routeVersion, value.hostEpoch),
      ),
      (_, _) => _reset(),
    );
    ref.listenManual(
      patchClashConfigProvider.select((value) => value.mode),
      (_, _) => _reset(),
    );
  }

  @override
  void startPolling() {
    super.startPolling();
    if (!_disposing && mounted) syncConnectionCounters();
    if (canPoll && !_watchingDirect) {
      _watchingDirect = true;
      _directProbe.watch(directOutbound);
    }
  }

  @override
  void stopPolling() {
    super.stopPolling();
    if (!_disposing && mounted) syncConnectionCounters();
    if (_watchingDirect) {
      _watchingDirect = false;
      _directProbe.unwatch(directOutbound);
    }
  }

  Future<void> _showDetails(RoutingDetailView details) async {
    if (_detailsOpen) return;
    _detailsOpen = true;
    if (_showGlobe && mounted) setState(() {});
    restartPolling();
    try {
      await showSheet<void>(context: context, builder: (_) => details);
    } finally {
      _detailsOpen = false;
      if (mounted) {
        if (_showGlobe) setState(() {});
        restartPolling();
      }
    }
  }

  @override
  void dispose() {
    _disposing = true;
    unawaited(_countries.close());
    super.dispose();
  }

  void _reset() {
    _request++;
    _countryEpoch++;
    _selector.clear();
    if (mounted) {
      setState(() {
        _connection = null;
        _ipCountries = const {};
        _failed = false;
      });
    }
    restartPolling();
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    final request = ++_request;
    if (ref.read(coreStatusProvider) != CoreStatus.connected) return;
    try {
      final connections =
          await (widget.connectionsReader?.call() ??
              Future.value(ref.read(connectionBookProvider).read().trackers));
      if (!isCurrent() || request != _request) return;
      final next = await _selector.selectAsync(connections);
      if (!isCurrent() || request != _request) return;
      setState(() {
        if (next?.id != _connection?.id) _ipCountries = const {};
        _connection = next;
        _failed = false;
      });
      unawaited(_fillCountries(next));
    } catch (_) {
      if (isCurrent() && request == _request) {
        _selector.clear();
        setState(() {
          _connection = null;
          _failed = true;
        });
      }
    }
  }

  Future<void> _fillCountries(TrackerInfo? connection) async {
    if (_countryPending || connection == null) return;
    final epoch = _countryEpoch;
    final metadata = connection.metadata;
    final addresses = <String>{
      if (_geography?.geoIps(metadata.sourceGeoIP) == null) metadata.sourceIP,
      if (_geography?.geoIps(metadata.destinationGeoIP) == null)
        metadata.destinationIP,
    }..remove('');
    if (addresses.isEmpty) return;
    _countryPending = true;
    try {
      final countries =
          await (widget.countryReader?.call(addresses.toList()) ??
              _countries.lookupAll(addresses.toList()));
      if (!mounted ||
          !canPoll ||
          epoch != _countryEpoch ||
          _connection?.id != connection.id) {
        return;
      }
      setState(() => _ipCountries = countries);
    } catch (_) {
    } finally {
      _countryPending = false;
    }
  }

  bool _canAnimateGlobe() =>
      _visible &&
      !_detailsOpen &&
      ref.watch(isStartProvider) &&
      !ref.watch(servicePausedProvider);

  @override
  Widget build(BuildContext context) {
    final l10n = context.appLocalizations;
    final direct = ref
        .watch(outboundIpProbeProvider)
        .entryOf(directOutbound)
        .value;
    final connection = _connection;
    final metadata = connection?.metadata;
    final geography = _geography;
    final from =
        geography?.geoIps(metadata?.sourceGeoIP ?? const []) ??
        geography?.country(direct?.countryCode ?? '') ??
        geography?.geoIps(_ipCountries[metadata?.sourceIP] ?? const []);
    final to =
        geography?.geoIps(metadata?.destinationGeoIP ?? const []) ??
        geography?.geoIps(_ipCountries[metadata?.destinationIP] ?? const []) ??
        (connection?.rule.toUpperCase() == 'GEOIP'
            ? geography?.country(connection!.rulePayload)
            : null);
    final chains = _connection?.chains ?? const <String>[];
    final directRoute = isDirectRoutingChain(chains);
    final node = directRoute ? null : chains.firstOrNull;
    final nodeExit = node == null
        ? null
        : ref.watch(outboundIpProbeProvider).entryOf(node).value;
    final via =
        geography?.country(nodeExit?.countryCode ?? '') ??
        (node == null ? null : geography?.node(node));
    final groups = ref.watch(groupsProvider).map((group) => group.name).toSet();
    final stops = <RouteMapPoint?>[
      from?.point,
      if (!directRoute) ...[
        for (final name in routingProxyHops(chains, groups))
          geography?.node(name)?.point,
      ],
      to?.point,
    ];
    final nodeLabel = node ?? (directRoute ? l10n.direct : l10n.unknown);
    final status = _failed ? l10n.routeUnavailable : l10n.routeNoConnection;
    final hideRouteInfo = ref.watch(
      appSettingProvider.select((value) => value.hideRouteInfo),
    );
    final hideIp = ref.watch(
      appSettingProvider.select((value) => value.hideIp),
    );
    String ip(String? value) => value == null || value.isEmpty
        ? l10n.unknown
        : hideIp
        ? '*****'
        : value;
    final fromText = ip(direct?.ip ?? metadata?.sourceIP);
    final host = metadata?.host ?? '';
    final targetText = host.isNotEmpty
        ? InternetAddress.tryParse(host) == null
              ? host
              : ip(host)
        : ip(metadata?.destinationIP);
    return ViewportVisibility(
      onChanged: (visible) {
        final changed = _visible != visible;
        _visible = visible;
        if (visible && _geography == null) {
          RoutingGeography.load()
              .then((value) {
                if (mounted) setState(() => _geography = value);
              })
              .catchError((Object _) {});
        }
        if (changed && _showGlobe && mounted) setState(() {});
        restartPolling();
      },
      child: RoutingCardBody(
        land: geography?.land ?? const [],
        stops: stops,
        title: l10n.routeBoard,
        obscureInfo: hideRouteInfo,
        globe: _showGlobe,
        animateMap: _canAnimateGlobe(),
        mapAction: DashboardIconButton(
          glyph: _showGlobe ? AppGlyphs.flatRouteMap : AppGlyphs.proxies,
          tooltip: _showGlobe ? l10n.routeMapFlat : l10n.routeMapGlobe,
          onPressed: () => setState(() => _showGlobe = !_showGlobe),
        ),
        privacyAction: Semantics(
          toggled: hideRouteInfo,
          child: DashboardIconButton(
            glyph: hideRouteInfo ? AppGlyphs.eyeOff : AppGlyphs.eye,
            tooltip: hideRouteInfo ? l10n.showRouteInfo : l10n.hideRouteInfo,
            onPressed: () => ref
                .read(appSettingProvider.notifier)
                .update(
                  (value) =>
                      value.copyWith(hideRouteInfo: !value.hideRouteInfo),
                ),
          ),
        ),
        from: fromText,
        fromLabel: l10n.routeDevice,
        viaLabel: l10n.routeNode,
        toLabel: l10n.routeDomain,
        via: connection == null ? status : nodeLabel,
        to: targetText,
        onTap: _connection == null
            ? null
            : () => _showDetails(
                RoutingDetailView(
                  connection: connection!,
                  direct: direct,
                  from: from,
                  via: via,
                  to: to,
                  land: geography?.land ?? const [],
                  stops: stops,
                  node: nodeLabel,
                  globe: _showGlobe,
                ),
              ),
      ),
    );
  }
}
