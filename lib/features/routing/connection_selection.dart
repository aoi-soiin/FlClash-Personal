import 'dart:math' as math;

import 'package:fl_clash/models/models.dart';
import 'package:flutter/foundation.dart';

class RoutingConnectionSelector {
  Map<int, int> _totals = {};

  int _revision = 0;

  void clear() {
    _revision++;
    _totals.clear();
  }

  Future<TrackerInfo?> selectAsync(List<TrackerInfo> connections) async {
    final revision = ++_revision;
    final result = connections.length > 512
        ? await compute(_selectSnapshot, (connections, _totals))
        : _selectSnapshot((connections, _totals));
    if (revision == _revision) _totals = result.$2;
    return result.$1;
  }

  TrackerInfo? select(List<TrackerInfo> connections) {
    final result = _selectSnapshot((connections, _totals));
    _totals = result.$2;
    return result.$1;
  }

  static (TrackerInfo?, Map<int, int>) _selectSnapshot(
    (List<TrackerInfo>, Map<int, int>) input,
  ) {
    final (connections, totals) = input;
    TrackerInfo? active;
    TrackerInfo? latest;
    var largest = 0;
    final next = <int, int>{};
    for (final connection in connections) {
      if (!isRoutingConnection(connection)) continue;
      final total = connection.upload + connection.download;
      final previous = totals[connection.id];
      next[connection.id] = total;
      final transferred = previous == null
          ? total
          : math.max(0, total - previous);
      if (latest == null || connection.start.isAfter(latest.start)) {
        latest = connection;
      }
      if (transferred > largest ||
          (transferred > 0 &&
              transferred == largest &&
              connection.start.isAfter(active!.start))) {
        largest = transferred;
        active = connection;
      }
    }
    return (active ?? latest, next);
  }
}

const _probeHosts = {
  'ipinfo.io',
  'api.ipify.org',
  'api64.ipify.org',
  'ipapi.co',
  'ip-api.com',
  'api.ip.sb',
  'ip.sb',
  'ifconfig.co',
  'ifconfig.me',
  'ipwho.is',
  'api.ipwhois.io',
  'ident.me',
  'icanhazip.com',
  'checkip.amazonaws.com',
  'connectivitycheck.gstatic.com',
  'www.gstatic.com',
};

bool isRoutingConnection(TrackerInfo connection) {
  final m = connection.metadata;
  final process = m.process.toLowerCase();
  final host = m.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
  if (m.destinationPort == '53' ||
      m.destinationPort == '853' ||
      m.network.toLowerCase() == 'dns' ||
      m.specialProxy.toUpperCase() == 'DNS' ||
      process == 'mihomo' ||
      process == 'clash' ||
      process == 'concord' ||
      process.startsWith('com.follow.clash') ||
      process.contains('flclash') ||
      _probeHosts.any((probe) => host == probe || host.endsWith('.$probe'))) {
    return false;
  }
  if (connection.chains.any(
    (chain) => chain == 'REJECT' || chain == 'REJECT-DROP',
  )) {
    return false;
  }
  return host.isNotEmpty || m.destinationIP.isNotEmpty;
}

bool isDirectRoutingChain(List<String> chains) =>
    chains.isEmpty || chains.first == 'DIRECT' || chains.first == 'PASS';

List<String> routingProxyHops(List<String> chains, Set<String> groups) =>
    isDirectRoutingChain(chains)
    ? const []
    : [
        for (final name in chains.reversed)
          if (!groups.contains(name) && name != 'DIRECT' && name != 'PASS')
            name,
      ];
