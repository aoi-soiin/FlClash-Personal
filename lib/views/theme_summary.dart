import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ThemeSummary extends ConsumerWidget {
  const ThemeSummary({
    super.key,
    required this.colorScheme,
    required this.floating,
    required this.compact,
    required this.compactOnRight,
    required this.screen,
  });

  final ColorScheme colorScheme;
  final bool floating;
  final bool compact;
  final bool compactOnRight;
  final Widget screen;

  Widget _dot(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(shape: AppShape.circle, color: color),
  );

  Widget _barIcon(ColorScheme colors) {
    if (compact) {
      return Container(
        width: 24,
        height: 13,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        alignment: compactOnRight
            ? Alignment.centerRight
            : Alignment.centerLeft,
        decoration: ShapeDecoration(
          shape: AppShape.xs,
          color: colors.surfaceContainerHigh,
        ),
        child: Container(
          width: 7,
          height: 7,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: AppShape.circle,
            color: colors.surface,
          ),
          child: _dot(3.2, colorScheme.primary),
        ),
      );
    }
    return Container(
      width: 24,
      height: 13,
      alignment: floating ? Alignment.center : Alignment.bottomCenter,
      decoration: ShapeDecoration(
        shape: AppShape.xs,
        color: colors.surfaceContainerHigh,
      ),
      child: Container(
        width: floating ? 20 : 24,
        height: 5.5,
        decoration: ShapeDecoration(
          shape: floating
              ? AppShape.full
              : AppShape.vertical(bottom: AppCorner.xs),
          color: colors.surface,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _dot(2.8, colorScheme.primary),
            for (var i = 0; i < 3; i++) _dot(1.8, colors.outline),
          ],
        ),
      ),
    );
  }

  String _themeModeText(AppLocalizations strings, ThemeMode mode, bool black) {
    final base = switch (mode) {
      ThemeMode.system => strings.auto,
      ThemeMode.light => strings.light,
      ThemeMode.dark => strings.dark,
    };
    return black ? '$base · ${strings.pureBlack}' : base;
  }

  String _navigationText(AppLocalizations strings) {
    if (compact) {
      final side = compactOnRight ? strings.capsuleRight : strings.capsuleLeft;
      return '${strings.capsuleNavigation} · $side';
    }
    return floating ? strings.floating : strings.docked;
  }

  String _glassText(AppLocalizations strings, LiquidGlassMode mode) =>
      switch (mode) {
        LiquidGlassMode.none => strings.none,
        LiquidGlassMode.standard => strings.standard,
        LiquidGlassMode.ultra => strings.ultra,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.appLocalizations;
    final theme = ref.watch(themeSettingProvider);
    final tabAnimation = ref.watch(
      appSettingProvider.select((state) => state.tabAnimation),
    );
    final systemScale = MediaQuery.textScalerOf(context).scale(1);
    final scale = theme.textScale.enable ? theme.textScale.scale : systemScale;
    final colors = context.colorScheme;
    final mobile = ViewScope.isMobileOf(context);
    final chipFill = context.raisedSurfaceLevel.colorOf(colors);

    Widget capsule(Widget icon, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: ShapeDecoration(shape: AppShape.full, color: chipFill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          ExcludeSemantics(child: icon),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption1.of(context, emphasized: true),
            ),
          ),
        ],
      ),
    );

    final width = mobile ? 102.0 : 116.0;
    final horizontalGap = mobile ? 16.0 : 20.0;
    final phone = SizedBox(width: width, child: screen);
    final summary = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(
              'Aa',
              style: AppTextStyle.title1
                  .of(context, emphasized: true)
                  .copyWith(fontFamily: theme.fontFamily),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                theme.fontFamily ?? strings.defaultText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            capsule(
              GlyphIcon(
                theme.pureBlack ? AppGlyphs.pureBlack : AppGlyphs.sun,
                size: 14,
              ),
              _themeModeText(strings, theme.themeMode, theme.pureBlack),
            ),
            capsule(_dot(13, colorScheme.primary), theme.colorStyle.label),
            capsule(_barIcon(colors), _navigationText(strings)),
            capsule(
              const GlyphIcon(AppGlyphs.liquidGlass, size: 14),
              _glassText(strings, theme.liquidGlass),
            ),
            capsule(
              const GlyphIcon(AppGlyphs.motion, size: 14),
              tabAnimation == TabAnimation.slide ? strings.slide : strings.fade,
            ),
            capsule(
              const GlyphIcon(AppGlyphs.textSize, size: 14),
              scale.percentText,
            ),
            if (theme.filledPrefixIcons)
              capsule(
                const GlyphIcon(AppGlyphs.iconTile, size: 14, fill: 1),
                strings.filledIcons,
              ),
          ],
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: context.listInsets.page(top: 4, bottom: 12),
          child: Row(
            mainAxisAlignment: mobile
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: horizontalGap,
            children: [
              phone,
              Expanded(child: summary),
            ],
          ),
        ),
        ColoredBox(
          color: colors.outlineVariant.withValues(alpha: 0.32),
          child: const SizedBox(height: 0.5, width: double.infinity),
        ),
      ],
    );
  }
}
