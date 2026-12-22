import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/features/ip_quality/labels.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/local_country_flag.dart';
import 'package:fl_clash/widgets/outbound_info_reveal.dart';
import 'package:fl_clash/widgets/outbound_probing_indicator.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';

bool get _androidDashboard =>
    system.isAndroid || const bool.fromEnvironment('ANDROID_DASHBOARD_PREVIEW');

const _ipChipGap = 4.0;

double outboundExitHeight(
  BuildContext context, {
  required AppTextStyle ip,
  required bool large,
}) =>
    ip.leading * DashboardDensityScope.scaleOf(context) +
    _ipChipGap +
    _chipHeight(large);

sealed class ExitFlag {
  const ExitFlag();
}

class AwaitedFlag extends ExitFlag {
  const AwaitedFlag();
}

class CountryFlag extends ExitFlag {
  const CountryFlag(this.code);

  final String code;
}

class UnknownFlag extends ExitFlag {
  const UnknownFlag();
}

class OutboundExitRow extends StatelessWidget {
  const OutboundExitRow({
    super.key,
    required this.info,
    required this.flag,
    required this.failed,
    required this.loading,
    required this.checking,
    required this.onRefresh,
    required this.quality,
    required this.active,
    required this.badgeSize,
    required this.ipStyle,
    required this.large,
    this.ipProbing = false,
    this.retainedInfo,
    this.retainedQuality,
    this.revealDelay = Duration.zero,
  });

  final IpInfo? info;
  final ExitFlag flag;
  final bool failed;
  final bool loading;
  final bool checking;
  final VoidCallback onRefresh;
  final IpQuality? quality;
  final bool active;
  final double badgeSize;
  final AppTextStyle ipStyle;
  final bool large;
  final bool ipProbing;
  final IpInfo? retainedInfo;
  final IpQuality? retainedQuality;
  final Duration revealDelay;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final style = DashboardText.figure(
      context,
      ipStyle,
      color: active ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
    ).copyWith(letterSpacing: 0);
    final ipHeight = ipStyle.leading * DashboardDensityScope.scaleOf(context);
    final info = this.info;
    final displayInfo = info ?? (failed ? null : retainedInfo);
    final appLocalizations = context.appLocalizations;
    final (Widget ip, Object ipIdentity) = info != null
        ? (
            Tooltip(
              message: appLocalizations.details(appLocalizations.outboundIp),
              child: FocusRing(
                shape: AppShape.xs,
                standsOff: true,
                child: PressRegion(
                  onTap: () => showIpQualitySheet(context, ip: info.ip),
                  shape: AppShape.xs,
                  overlay: PressRegion.focusOverlay,
                  child: OutboundGhostScan(
                    active: ipProbing,
                    child: _IpText(ip: info.ip, style: style),
                  ),
                ),
              ),
            ),
            'ip:${info.ip}',
          )
        : failed
        ? (
            Text(
              appLocalizations.serviceFailed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(color: colorScheme.error),
            ),
            'failed',
          )
        : displayInfo != null
        ? (
            OutboundGhostScan(
              active: true,
              child: _IpText(ip: displayInfo.ip, style: style),
            ),
            'ip:${displayInfo.ip}',
          )
        : (OutboundSignalDots(height: ipHeight), 'probing');
    return Row(
      spacing: 12,
      children: [
        _CountryBadge(
          flag: flag,
          size: badgeSize,
          active: active,
          checking: checking,
          failed: failed,
          onRefresh: onRefresh,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: ipHeight,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutboundInfoReveal(
                    identity: ipIdentity,
                    delay: info != null ? revealDelay : Duration.zero,
                    enabled: _androidDashboard,
                    child: ip,
                  ),
                ),
              ),
              const SizedBox(height: _ipChipGap),
              if (failed)
                OutboundInfoReveal(
                  identity: 'failed-hint',
                  enabled: _androidDashboard,
                  child: SizedBox(
                    height: _chipHeight(large),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        appLocalizations.tapIconToRetry,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashboardText.label(context),
                      ),
                    ),
                  ),
                )
              else
                _IpChips(
                  quality: quality,
                  retainedQuality: retainedQuality,
                  loading: loading,
                  ipProbing: ipProbing,
                  revealDelay: revealDelay,
                  large: large,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IpText extends ConsumerWidget {
  const _IpText({required this.ip, required this.style});

  final String ip;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hideIp = ref.watch(
      appSettingProvider.select((state) => state.hideIp),
    );
    return DashboardFitText(hideIp ? IpQualityText.mask : ip, style: style);
  }
}

double _chipHeight(bool large) => large ? 28 : 24;

class _IpChips extends StatelessWidget {
  const _IpChips({
    required this.quality,
    required this.retainedQuality,
    required this.loading,
    required this.ipProbing,
    required this.revealDelay,
    required this.large,
  });

  final IpQuality? quality;
  final IpQuality? retainedQuality;
  final bool loading;
  final bool ipProbing;
  final Duration revealDelay;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final height = _chipHeight(large);
    final shown = quality ?? (loading ? retainedQuality : null);
    final ghost = quality != null
        ? ipProbing
        : (loading && retainedQuality != null);
    final baseDelay = revealDelay > Duration.zero
        ? revealDelay + const Duration(milliseconds: 65)
        : Duration.zero;
    final Widget content = switch (shown) {
      final quality? => OutboundGhostScan(
        active: ghost,
        dim: true,
        child: Row(
          spacing: 6,
          children: [
            OutboundInfoReveal(
              identity: ('type', quality.ip, quality.type),
              delay: baseDelay,
              style: OutboundRevealStyle.chip,
              enabled: _androidDashboard,
              child: Semantics(
                label: quality.type.label(context),
                excludeSemantics: true,
                child: DashboardChip(
                  label: quality.type.shortLabel(context),
                  large: large,
                ),
              ),
            ),
            if (quality.level case final level?)
              OutboundInfoReveal(
                identity: ('level', quality.ip, level),
                delay: baseDelay + const Duration(milliseconds: 65),
                style: OutboundRevealStyle.chip,
                enabled: _androidDashboard,
                child: _QualityChip(level: level, large: large),
              ),
          ],
        ),
      ),
      null when loading => OutboundInfoReveal(
        identity: 'chips-probing',
        enabled: _androidDashboard,
        child: OutboundProbingChips(height: height),
      ),
      null => OutboundInfoReveal(
        identity: 'chips-unknown',
        style: OutboundRevealStyle.chip,
        enabled: _androidDashboard,
        child: DashboardChip(
          label: context.appLocalizations.ipTypeUnknown,
          large: large,
        ),
      ),
    };
    return SizedBox(
      height: height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: content,
      ),
    );
  }
}

class _QualityChip extends StatelessWidget {
  const _QualityChip({required this.level, required this.large});

  final IpQualityLevel level;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${context.appLocalizations.ipQuality} ${level.label(context)}',
      excludeSemantics: true,
      child: DashboardChip(
        label: level.shortLabel(context),
        tone: switch (level) {
          IpQualityLevel.good => DashboardChipTone.ok,
          IpQualityLevel.normal => DashboardChipTone.idle,
          IpQualityLevel.risky => DashboardChipTone.error,
        },
        large: large,
      ),
    );
  }
}

class _CountryBadge extends StatefulWidget {
  const _CountryBadge({
    required this.flag,
    required this.size,
    required this.active,
    required this.checking,
    required this.failed,
    required this.onRefresh,
  });

  final ExitFlag flag;
  final double size;
  final bool active;
  final bool checking;
  final bool failed;
  final VoidCallback onRefresh;

  @override
  State<_CountryBadge> createState() => _CountryBadgeState();
}

class _CountryBadgeState extends State<_CountryBadge> {
  var _hovered = false;
  var _focused = false;
  String? _shownCode;

  String? _knownCode(String raw) {
    final normalized = raw.trim().toUpperCase();
    final canonical = normalized == 'UK' ? 'GB' : normalized;
    return localCountryFlags.containsKey(canonical) ? raw : null;
  }

  @override
  void initState() {
    super.initState();
    if (!widget.failed) {
      if (widget.flag case CountryFlag(:final code)) {
        _shownCode = _knownCode(code);
      }
    }
  }

  @override
  void didUpdateWidget(_CountryBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.failed) {
      _shownCode = null;
      return;
    }
    switch (widget.flag) {
      case CountryFlag(:final code):
        _shownCode = _knownCode(code);
      case UnknownFlag():
        _shownCode = null;
      case AwaitedFlag():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final foreground = widget.active
        ? colorScheme.onSurface
        : colorScheme.onSurfaceVariant;
    final enabled = !widget.checking;
    final size = widget.size;
    final flag = widget.flag;
    final activeCode = switch (flag) {
      CountryFlag(:final code) => code,
      AwaitedFlag() => _shownCode,
      UnknownFlag() => null,
    };
    final tooltip = context.appLocalizations.retry;
    final unknown = _UnknownCountry(size: size, color: foreground);
    final placeholder = LocalCountryFlagPlaceholder(size: size);
    final Widget visual;
    if (widget.failed) {
      visual = LocalCountryFlag(
        countryCode: null,
        size: size,
        signalState: CountryFlagSignalState.failed,
        fallback: unknown,
        placeholder: placeholder,
      );
    } else if (flag is UnknownFlag) {
      visual = unknown;
    } else if (flag is AwaitedFlag && activeCode == null) {
      visual = LocalCountryFlag(
        countryCode: null,
        size: size,
        refreshing: true,
        signalState: CountryFlagSignalState.probing,
        fallback: unknown,
        placeholder: placeholder,
      );
    } else {
      visual = LocalCountryFlag(
        countryCode: activeCode,
        size: size,
        refreshing: widget.checking || flag is AwaitedFlag,
        fallback: unknown,
        placeholder: placeholder,
      );
    }
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: PressRegion(
          onTap: enabled ? widget.onRefresh : null,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          child: ElasticPress(
            enabled: enabled,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ShapeDecoration(
                color: foreground.withValues(
                  alpha: enabled && _hovered ? 0.08 : 0,
                ),
                shape: AppShape.sm.copyWith(
                  side: _focused ? focusRingSide(colorScheme) : BorderSide.none,
                ),
              ),
              child: visual,
            ),
          ),
        ),
      ),
    );
  }
}

class _UnknownCountry extends StatelessWidget {
  const _UnknownCountry({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).tone2,
        shape: AppShape.sm,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: GlyphIcon(AppGlyphs.proxies, size: size * 0.42, color: color),
        ),
      ),
    );
  }
}
