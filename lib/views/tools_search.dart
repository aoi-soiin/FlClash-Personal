import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/config/filters.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/config/icon_sets.dart';
import 'package:fl_clash/views/config/mitm.dart';
import 'package:fl_clash/views/config/mitm_certificate.dart';
import 'package:fl_clash/views/config/mitm_modules.dart';
import 'package:fl_clash/views/config/network.dart';
import 'package:fl_clash/views/config/on_demand.dart';
import 'package:fl_clash/views/config/providers.dart';
import 'package:fl_clash/views/config/rules.dart';
import 'package:fl_clash/views/config/scripts.dart';
import 'package:fl_clash/views/config/tailscale.dart';
import 'package:fl_clash/views/config/user_agents.dart';
import 'package:fl_clash/views/developer.dart';
import 'package:fl_clash/views/disclaimer.dart';
import 'package:fl_clash/views/font_family.dart';
import 'package:fl_clash/views/hotkey.dart';
import 'package:fl_clash/views/profiles/custom/custom_proxies.dart';
import 'package:fl_clash/views/profiles/resources.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

class ToolsSearchEntry {
  final String title;
  final String? section;
  final Glyph glyph;
  final List<String> keywords;
  final WidgetBuilder? builder;
  final WidgetBuilder? itemBuilder;
  final bool forceFull;

  const ToolsSearchEntry({
    required this.title,
    this.section,
    required this.glyph,
    this.keywords = const [],
    this.builder,
    this.itemBuilder,
    this.forceFull = false,
  });

  bool matches(List<String> tokens) {
    final fields = [
      title.toLowerCase(),
      if (section != null) section!.toLowerCase(),
      for (final keyword in keywords) keyword.toLowerCase(),
    ];
    for (final token in tokens) {
      if (!fields.any((field) => field.contains(token))) {
        return false;
      }
    }
    return true;
  }

  Widget buildTile(BuildContext context) {
    if (itemBuilder != null) {
      return itemBuilder!(context);
    }
    return ListItem.open(
      leading: GlyphIcon(glyph),
      title: Text(title),
      subtitle: section == null ? null : Text(section!),
      builder: builder,
      forceFull: forceFull,
    );
  }
}

List<ToolsSearchEntry> filterToolsSearchEntries(
  BuildContext context, {
  required String query,
  required List<NavigationItem> navigationItems,
  required bool developerMode,
  required WidgetBuilder localeItemBuilder,
}) {
  final tokens = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty)
      .toList();
  if (tokens.isEmpty) {
    return const [];
  }
  final l = context.appLocalizations;
  final entries = <ToolsSearchEntry>[
    ..._topLevelEntries(
      l,
      navigationItems: navigationItems,
      developerMode: developerMode,
      localeItemBuilder: localeItemBuilder,
    ),
    ..._themeEntries(l),
    ..._advancedEntries(l),
    ..._customResourceAndMitmEntries(l),
    ..._generalEntries(l),
    ..._backupAndAboutEntries(l),
  ];
  return [
    for (final entry in entries)
      if (entry.matches(tokens)) entry,
  ];
}

List<ToolsSearchEntry> _topLevelEntries(
  AppLocalizations l, {
  required List<NavigationItem> navigationItems,
  required bool developerMode,
  required WidgetBuilder localeItemBuilder,
}) {
  return [
    for (final item in navigationItems)
      ToolsSearchEntry(
        title: item.label.label,
        glyph: item.glyph,
        builder: item.builder,
        forceFull: item.modes.contains(NavigationItemMode.moreFull),
      ),
    ToolsSearchEntry(
      title: l.language,
      section: l.settings,
      glyph: AppGlyphs.language,
      keywords: const ['locale'],
      itemBuilder: localeItemBuilder,
    ),
    ToolsSearchEntry(
      title: l.theme,
      section: l.settings,
      glyph: AppGlyphs.paintbrush,
      builder: (_) => const ThemeView(),
    ),
    if (system.isDesktop)
      ToolsSearchEntry(
        title: l.hotkeyManagement,
        section: l.settings,
        glyph: AppGlyphs.keyboard,
        builder: (_) => const HotKeyView(),
      ),
    if (system.isAndroid)
      ToolsSearchEntry(
        title: l.accessControl,
        section: l.coreGroup,
        glyph: AppGlyphs.appsList,
        keywords: [l.app, 'VPN'],
        builder: (_) => const AccessView(),
      ),
    ToolsSearchEntry(
      title: l.backupAndRestore,
      section: l.settings,
      glyph: AppGlyphs.backupRestore,
      keywords: [l.backup, l.restore, l.remote, l.local, 'WebDAV'],
      builder: (_) => const BackupAndRestore(),
    ),
    ToolsSearchEntry(
      title: l.profileResources,
      section: l.profiles,
      glyph: AppGlyphs.resourceBox,
      builder: (_) => const ProfileResourcesView(),
    ),
    ToolsSearchEntry(
      title: l.general,
      section: l.settings,
      glyph: AppGlyphs.settings,
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.disclaimer,
      section: l.other,
      glyph: AppGlyphs.gavel,
      builder: (_) => const DisclaimerView(),
    ),
    if (developerMode)
      ToolsSearchEntry(
        title: l.developerMode,
        section: l.other,
        glyph: AppGlyphs.cpu,
        builder: (_) => const DeveloperView(),
      ),
    ToolsSearchEntry(
      title: l.about,
      section: l.other,
      glyph: AppGlyphs.info,
      keywords: [l.update, l.autoCheckUpdate],
      builder: (_) => const AboutView(),
    ),
  ];
}

List<ToolsSearchEntry> _themeEntries(AppLocalizations l) {
  return [
    ToolsSearchEntry(
      title: l.themeMode,
      section: l.theme,
      glyph: AppGlyphs.sun,
      keywords: [l.auto, l.light, l.dark],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.pureBlackMode,
      section: l.theme,
      glyph: AppGlyphs.pureBlack,
      keywords: [l.pureBlack, 'AMOLED', 'OLED'],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.themeColor,
      section: l.theme,
      glyph: AppGlyphs.palette,
      keywords: [l.color],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.navigationBarStyle,
      section: l.theme,
      glyph: AppGlyphs.layers,
      keywords: [
        l.floating,
        l.docked,
        l.capsuleNavigation,
        l.capsuleCollapsePosition,
      ],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.tabAnimation,
      section: l.theme,
      glyph: AppGlyphs.motion,
      keywords: [l.slide, l.fade],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.liquidGlass,
      section: l.theme,
      glyph: AppGlyphs.liquidGlass,
      keywords: [l.standard, l.ultra],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.listIcons,
      section: l.theme,
      glyph: AppGlyphs.iconTile,
      keywords: [l.filledIcons],
      builder: (_) => const ThemeView(),
    ),
    ToolsSearchEntry(
      title: l.fontFamily,
      section: l.theme,
      glyph: AppGlyphs.font,
      builder: (_) => const FontFamilyView(),
    ),
    ToolsSearchEntry(
      title: l.textScale,
      section: l.theme,
      glyph: AppGlyphs.textSize,
      builder: (_) => const ThemeView(),
    ),
  ];
}

List<ToolsSearchEntry> _advancedEntries(AppLocalizations l) {
  Widget networkPage(BuildContext _) =>
      BaseScaffold(title: l.network, body: const NetworkListView());
  final basicResources = '${l.profileResources} · ${l.resourcesBasic}';
  return [
    ToolsSearchEntry(
      title: l.network,
      section: l.coreGroup,
      glyph: AppGlyphs.key,
      keywords: [
        'VPN',
        'TUN',
        'IPv6',
        'MTU',
        l.tun,
        l.allowBypass,
        l.systemProxy,
        l.dnsHijacking,
        l.bypassPrivateRoute,
        l.bypassDomain,
        l.routeAddress,
        l.routeExcludeAddress,
      ],
      builder: networkPage,
    ),
    ToolsSearchEntry(
      title: l.tun,
      section: '${l.coreGroup} · ${l.network}',
      glyph: AppGlyphs.key,
      keywords: ['VPN', 'TUN', 'MTU', 'IPv6', l.bypassPrivateRoute],
      builder: networkPage,
    ),
    ToolsSearchEntry(
      title: 'DNS',
      section: l.coreGroup,
      glyph: AppGlyphs.dns,
      keywords: [
        'Fake-IP',
        'Nameserver',
        'GeoIP',
        'GeoSite',
        l.dnsMode,
        l.fakeipRange,
        l.fakeipFilter,
        l.fallbackFilter,
        l.useHosts,
        l.respectRules,
      ],
      builder: (_) => const DnsView(),
    ),
    ToolsSearchEntry(
      title: l.addedRules,
      section: basicResources,
      glyph: AppGlyphs.rules,
      builder: (_) => const AddedRulesView(),
    ),
    ToolsSearchEntry(
      title: l.script,
      section: basicResources,
      glyph: AppGlyphs.code,
      builder: (_) => const ScriptsView(),
    ),
    ToolsSearchEntry(
      title: l.tailscale,
      section: l.coreGroup,
      glyph: AppGlyphs.computer,
      keywords: [l.tailnetSettings, 'Tailnet'],
      builder: (_) => const TailscaleView(),
    ),
  ];
}

List<ToolsSearchEntry> _customResourceAndMitmEntries(AppLocalizations l) {
  final customSection = '${l.profileResources} · ${l.resourcesAdvanced}';
  return [
    ToolsSearchEntry(
      title: l.proxies,
      section: customSection,
      glyph: AppGlyphs.proxies,
      builder: (_) => const CustomProxiesView(),
    ),
    ToolsSearchEntry(
      title: l.ruleProviders,
      section: customSection,
      glyph: AppGlyphs.resources,
      builder: (_) => const ClashProvidersView(),
    ),
    ToolsSearchEntry(
      title: l.filters,
      section: customSection,
      glyph: AppGlyphs.filter,
      builder: (_) => const FiltersView(),
    ),
    ToolsSearchEntry(
      title: l.iconSets,
      section: customSection,
      glyph: AppGlyphs.photos,
      builder: (_) => const IconSetsView(),
    ),
    ToolsSearchEntry(
      title: l.httpsDecryption,
      section: l.mitm,
      glyph: AppGlyphs.lockOpen,
      keywords: [l.mitm, 'HTTPS'],
      itemBuilder: (_) => const MitmEnableItem(),
    ),
    ToolsSearchEntry(
      title: l.certificate,
      section: l.mitm,
      glyph: AppGlyphs.certificate,
      keywords: [
        l.mitm,
        l.installCertificate,
        l.exportCertificate,
        l.regenerateCertificate,
        l.removeCertificate,
        'CA',
      ],
      itemBuilder: (_) => MitmCertificateItem(isAndroid: system.isAndroid),
    ),
    ToolsSearchEntry(
      title: l.mitmModules,
      section: l.mitm,
      glyph: AppGlyphs.puzzle,
      builder: (_) => const MitmModulesView(),
    ),
    ToolsSearchEntry(
      title: l.hostname,
      section: l.mitm,
      glyph: AppGlyphs.target,
      keywords: [l.mitm],
      itemBuilder: (_) => const MitmHostnameItem(),
    ),
    ToolsSearchEntry(
      title: '${l.mitm} · ${l.options}',
      section: l.mitm,
      glyph: AppGlyphs.sliders,
      builder: (_) => const MitmOptionsView(),
    ),
  ];
}

List<ToolsSearchEntry> _generalEntries(AppLocalizations l) {
  return [
    ToolsSearchEntry(
      title: l.startupAndBackground,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [
        l.autoLaunch,
        l.autoRun,
        l.minimizeOnExit,
        l.exclude,
        l.showNotificationStopAction,
      ],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.onDemand,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: const ['Wi-Fi', 'SSID'],
      builder: (_) => const OnDemandView(),
    ),
    ToolsSearchEntry(
      title: l.userAgent,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: const ['UA'],
      builder: (_) => const UserAgentsView(),
    ),
    ToolsSearchEntry(
      title: l.port,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [l.inbound, l.authentication],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.allowLan,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: ['LAN', l.inbound],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.externalController,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [
        l.externalControllerSecret,
        l.externalControllerCors,
        'API',
        'CORS',
      ],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.delayTestTimeout,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [l.connection],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.trafficUsage,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [
        l.onlyStatisticsProxy,
        l.alwaysFindProcess,
        l.autoCloseConnections,
      ],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: 'Hosts',
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [l.appendSystemDns, l.core],
      builder: (_) => const GeneralView(),
    ),
    ToolsSearchEntry(
      title: l.logcat,
      section: l.general,
      glyph: AppGlyphs.settings,
      keywords: [l.logsAndDiagnostics],
      builder: (_) => const GeneralView(),
    ),
  ];
}

List<ToolsSearchEntry> _backupAndAboutEntries(AppLocalizations l) {
  return [
    ToolsSearchEntry(
      title: 'WebDAV',
      section: l.backupAndRestore,
      glyph: AppGlyphs.backupRestore,
      keywords: [l.remote, l.backup, l.restore, l.restoreStrategy],
      builder: (_) => const BackupAndRestore(),
    ),
    ToolsSearchEntry(
      title: l.autoCheckUpdate,
      section: l.about,
      glyph: AppGlyphs.autoCheckUpdate,
      keywords: [l.update],
      builder: (_) => const AboutView(),
    ),
  ];
}
