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

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final style = DashboardText.figure(
      context,
      ipStyle,
      color: active ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
    ).copyWith(letterSpacing: 0);
    final info = this.info;
    final appLocalizations = context.appLocalizations;
    final Widget ip = info != null
        ? Tooltip(
            message: appLocalizations.details(appLocalizations.outboundIp),
            child: FocusRing(
              shape: AppShape.xs,
              standsOff: true,
              child: PressRegion(
                onTap: () => showIpQualitySheet(context, ip: info.ip),
                shape: AppShape.xs,
                overlay: PressRegion.focusOverlay,
                child: _IpText(ip: info.ip, style: style),
              ),
            ),
          )
        : failed
        ? Text(
            appLocalizations.serviceFailed,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(color: colorScheme.error),
          )
        : SkeletonText(width: 140, style: style);
    return Row(
      spacing: 12,
      children: [
        _CountryBadge(
          flag: flag,
          size: badgeSize,
          active: active,
          checking: checking,
          onRefresh: onRefresh,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height:
                    ipStyle.leading * DashboardDensityScope.scaleOf(context),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutboundInfoReveal(
                    identity: info?.ip ?? (failed ? 'failed' : 'loading'),
                    enabled: _androidDashboard,
                    child: ip,
                  ),
                ),
              ),
              const SizedBox(height: _ipChipGap),
              OutboundInfoReveal(
                identity: (
                  quality?.ip,
                  quality?.type,
                  quality?.level,
                  quality == null && loading,
                  failed,
                ),
                enabled: _androidDashboard,
                child: failed
                    ? SizedBox(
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
                      )
                    : _IpChips(
                        quality: quality,
                        loading: loading,
                        large: large,
                      ),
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
    required this.loading,
    required this.large,
  });

  final IpQuality? quality;
  final bool loading;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final height = _chipHeight(large);
    return SizedBox(
      height: height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          spacing: 6,
          children: switch (quality) {
            final quality? => [
              Semantics(
                label: quality.type.label(context),
                excludeSemantics: true,
                child: DashboardChip(
                  label: quality.type.shortLabel(context),
                  large: large,
                ),
              ),
              if (quality.level case final level?)
                _QualityChip(level: level, large: large),
            ],
            null when loading => [
              for (var i = 0; i < 2; i++)
                SkeletonPill(width: 48, height: height),
            ],
            null => [
              DashboardChip(
                label: context.appLocalizations.ipTypeUnknown,
                large: large,
              ),
            ],
          },
        ),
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
    required this.onRefresh,
  });

  final ExitFlag flag;
  final double size;
  final bool active;
  final bool checking;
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
    if (widget.flag case CountryFlag(:final code)) {
      _shownCode = _knownCode(code);
    }
  }

  @override
  void didUpdateWidget(_CountryBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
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
              child: switch (flag) {
                UnknownFlag() => unknown,
                AwaitedFlag() when activeCode == null => placeholder,
                _ => LocalCountryFlag(
                  countryCode: activeCode,
                  size: size,
                  refreshing: widget.checking || flag is AwaitedFlag,
                  fallback: unknown,
                  placeholder: placeholder,
                ),
              },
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
