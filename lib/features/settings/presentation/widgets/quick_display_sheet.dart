import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/responsive/screen_type.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_mode.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/quran_font_family.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../quran/data/sample_mushaf_pages.dart';

/// نافذة التحكم السريع في الثيمات الخمسة، خطوط المصحف، تخطيط الصفحات، ومحاكي الشاشات
Future<void> showQuickDisplaySheet(BuildContext context) {
  final layout = ResponsiveScope.of(context);
  final themeController = ThemeScope.of(context);
  final fontController = FontScaleScope.of(context);
  final responsiveController = ResponsiveScope.controllerOf(context);
  final screenSize = MediaQuery.sizeOf(context);

  if (screenSize.width >= 640) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final mediaSize = MediaQuery.sizeOf(dialogContext);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 20,
          ),
          constraints: BoxConstraints(
            maxWidth: math.min(mediaSize.width - 48, 920),
            maxHeight: math.min(mediaSize.height - 40, 680),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ThemeScope(
            controller: themeController,
            child: FontScaleScope(
              controller: fontController,
              child: ResponsiveScope(
                info: layout,
                controller: responsiveController,
                child: const _QuickDisplayPanel(),
              ),
            ),
          ),
        );
      },
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: BoxConstraints(maxHeight: screenSize.height * 0.88),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return ThemeScope(
        controller: themeController,
        child: FontScaleScope(
          controller: fontController,
          child: ResponsiveScope(
            info: layout,
            controller: responsiveController,
            child: const _QuickDisplayPanel(),
          ),
        ),
      );
    },
  );
}

class _QuickDisplayPanel extends StatelessWidget {
  const _QuickDisplayPanel();

  @override
  Widget build(BuildContext context) {
    final themeController = ThemeScope.of(context);
    final fontController = FontScaleScope.of(context);
    final responsiveController = ResponsiveScope.controllerOf(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge([
        themeController,
        fontController,
        responsiveController,
      ]),
      builder: (context, _) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. شريط عنوان ثابت ومدمج
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 20, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 22,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'إعدادات العرض والتجاوب',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // 2. المحتوى المتجاوب (صف ثيمات أفقي + عمودان على الشاشات المتوسطة والعريضة)
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 640;

                      final fontsSection = _QuranFontsSection(
                        fontController: fontController,
                        compactCard: isWide,
                      );
                      final fontSizeSection = _FontScaleControlCard(
                        fontController: fontController,
                      );
                      final layoutSection = _SpreadLayoutSection(
                        responsiveController: responsiveController,
                      );
                      final bottomBarToggleSection = _ReaderBottomBarToggleCard(
                        responsiveController: responsiveController,
                      );
                      final presetsSection = _DevicePresetsSection(
                        responsiveController: responsiveController,
                      );

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ThemesStripSection(
                            themeController: themeController,
                            availableWidth: constraints.maxWidth,
                          ),
                          const SizedBox(height: 16),
                          if (isWide)
                            Row(
                              key: const ValueKey('quick_display_wide_layout'),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 12, child: fontsSection),
                                const SizedBox(width: 18),
                                Expanded(
                                  flex: 9,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      fontSizeSection,
                                      const SizedBox(height: 14),
                                      layoutSection,
                                      const SizedBox(height: 14),
                                      bottomBarToggleSection,
                                      const SizedBox(height: 14),
                                      presetsSection,
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            Column(
                              key: const ValueKey(
                                'quick_display_compact_layout',
                              ),
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                fontSizeSection,
                                const SizedBox(height: 16),
                                fontsSection,
                                const SizedBox(height: 16),
                                layoutSection,
                                const SizedBox(height: 16),
                                bottomBarToggleSection,
                                const SizedBox(height: 16),
                                presetsSection,
                              ],
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _ThemesStripSection extends StatelessWidget {
  const _ThemesStripSection({
    required this.themeController,
    required this.availableWidth,
  });

  final ThemeController themeController;
  final double availableWidth;

  @override
  Widget build(BuildContext context) {
    const spacing = 8.0;
    final columns = availableWidth >= 700 ? 6 : (availableWidth >= 360 ? 3 : 2);
    final cardWidth = (availableWidth - spacing * (columns - 1)) / columns;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('المظهر والثيم'),
        const SizedBox(height: 8),
        Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final mode in AppThemeMode.values)
              SizedBox(
                width: cardWidth,
                child: _ThemeOptionCard(
                  mode: mode,
                  selected: themeController.mode == mode,
                  compact: columns == 6,
                  onTap: () => themeController.setMode(mode),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FontScaleControlCard extends StatelessWidget {
  const _FontScaleControlCard({required this.fontController});

  final FontScaleController fontController;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canDecrease = fontController.scale > FontScaleController.minScale;
    final canIncrease = fontController.scale < FontScaleController.maxScale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('حجم الخط'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'تصغير الخط',
                visualDensity: VisualDensity.compact,
                onPressed: canDecrease ? fontController.decrease : null,
                icon: const Icon(Icons.remove_rounded, size: 20),
              ),
              Expanded(
                child: Text(
                  '${toArabicDigits(fontController.percentage)}٪',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'تكبير الخط',
                visualDensity: VisualDensity.compact,
                onPressed: canIncrease ? fontController.increase : null,
                icon: const Icon(Icons.add_rounded, size: 20),
              ),
              if (fontController.percentage != 100)
                IconButton(
                  tooltip: 'استعادة الحجم الافتراضي',
                  visualDensity: VisualDensity.compact,
                  onPressed: fontController.reset,
                  icon: Icon(
                    Icons.restart_alt_rounded,
                    size: 19,
                    color: colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuranFontsSection extends StatelessWidget {
  const _QuranFontsSection({
    required this.fontController,
    required this.compactCard,
  });

  final FontScaleController fontController;
  final bool compactCard;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('خط المصحف الشريف'),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 8.0;
            final columns = constraints.maxWidth >= 320 ? 2 : 1;
            final cardWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final font in QuranFontFamily.values)
                  SizedBox(
                    width: cardWidth,
                    child: _QuranFontOptionCard(
                      font: font,
                      selected: fontController.quranFont == font,
                      compact: compactCard,
                      onTap: () => fontController.setQuranFont(font),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SpreadLayoutSection extends StatelessWidget {
  const _SpreadLayoutSection({required this.responsiveController});

  final ResponsiveController responsiveController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('تخطيط صفحات المصحف'),
        const SizedBox(height: 8),
        SegmentedButton<SpreadPreference>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            ),
          ),
          segments: [
            for (final pref in SpreadPreference.values)
              ButtonSegment<SpreadPreference>(
                value: pref,
                label: Text(
                  pref.labelAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
          ],
          selected: {responsiveController.spreadPreference},
          onSelectionChanged: (selection) {
            responsiveController.setSpreadPreference(selection.first);
          },
        ),
      ],
    );
  }
}

class _ReaderBottomBarToggleCard extends StatelessWidget {
  const _ReaderBottomBarToggleCard({required this.responsiveController});

  final ResponsiveController responsiveController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: SwitchListTile.adaptive(
        key: const ValueKey('toggle_reader_bottom_bar_switch'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'شريط أدوات القارئ السفلي',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'إظهار أو إخفاء شريط السور والتنقل والأدوات',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        value: responsiveController.showReaderBottomBar,
        onChanged: responsiveController.setShowReaderBottomBar,
      ),
    );
  }
}

class _DevicePresetsSection extends StatelessWidget {
  const _DevicePresetsSection({required this.responsiveController});

  final ResponsiveController responsiveController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(
          'معاينة واختبار الشاشات (موبايل / قابل للطي / تابلت / ماك بوك)',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in SimulatedDevicePreset.values)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  preset.labelAr,
                  style: const TextStyle(fontSize: 12),
                ),
                selected: responsiveController.devicePreset == preset,
                onSelected: (_) {
                  responsiveController.setDevicePreset(preset);
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _QuranFontOptionCard extends StatelessWidget {
  const _QuranFontOptionCard({
    required this.font,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final QuranFontFamily font;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: 0.14)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('quran_font_${font.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: compact ? 8 : 10,
            horizontal: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: font.fontFamily,
                  fontFamilyFallback: AppTheme.quranFontFallback,
                  fontSize: ((compact ? 15 : 16) * font.sizeMultiplier).clamp(
                    13.0,
                    18.5,
                  ),
                  height: 1.65,
                  color: colorScheme.onSurface,
                ),
              ),
              SizedBox(height: compact ? 4 : 6),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          font.labelAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          font.originAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 17,
                      color: colorScheme.primary,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.mode,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final previewBg = switch (mode) {
      AppThemeMode.day => const Color(0xFFFFFDF6),
      AppThemeMode.night => const Color(0xFF0B0E12),
      AppThemeMode.midnight => const Color(0xFF0A0F1F),
      AppThemeMode.madinah => const Color(0xFF0B3B2A),
      AppThemeMode.chromatic => const Color(0xFFF6F2EA),
      AppThemeMode.mono => const Color(0xFFF4F4F0),
    };
    final previewFg = switch (mode) {
      AppThemeMode.day => const Color(0xFF0E5A4A),
      AppThemeMode.night => const Color(0xFF4DB69E),
      AppThemeMode.midnight => const Color(0xFF00D4FF),
      AppThemeMode.madinah => const Color(0xFFE5BE5C),
      AppThemeMode.chromatic => const Color(0xFF4E6E67),
      AppThemeMode.mono => const Color(0xFF2B2B28),
    };

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: 0.14)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('theme_option_${mode.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: compact ? 10 : 11,
            horizontal: compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Container(
                width: compact ? 34 : 38,
                height: compact ? 34 : 38,
                decoration: BoxDecoration(
                  color: previewBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: previewFg.withValues(alpha: 0.5)),
                ),
                child: Icon(
                  mode.icon,
                  color: previewFg,
                  size: compact ? 18 : 20,
                ),
              ),
              SizedBox(height: compact ? 6 : 8),
              Text(
                mode.labelAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 12.5 : 13.5,
                  color: selected ? colorScheme.primary : colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                mode.subtitleAr,
                textAlign: TextAlign.center,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
