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

  if (layout.screenSize.width >= 720) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          constraints: const BoxConstraints(maxWidth: 540),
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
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
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [

                // 1. اختيار المظهر والثيم (نهاري - ليلي - ميدنايت - Chromatic - Mono)
                Text(
                  'المظهر والثيم',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const spacing = 8.0;
                    final columns = constraints.maxWidth >= 420 ? 3 : 2;
                    final cardWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) /
                        columns;

                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        for (final mode in AppThemeMode.values)
                          SizedBox(
                            width: cardWidth,
                            child: _ThemeOptionCard(
                              mode: mode,
                              selected: themeController.mode == mode,
                              onTap: () => themeController.setMode(mode),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 22),

                // 2. أشهر خطوط المصحف الشريف مع معاينة حية لكل خط
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'خط المصحف الشريف',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (fontController.percentage != 100)
                      TextButton.icon(
                        onPressed: fontController.reset,
                        icon: const Icon(Icons.restart_alt_rounded, size: 16),
                        label: Text(
                          'حجم ${toArabicDigits(fontController.percentage)}٪',
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const spacing = 8.0;
                    final columns = constraints.maxWidth >= 340 ? 2 : 1;
                    final cardWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) /
                        columns;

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
                              onTap: () => fontController.setQuranFont(font),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 22),

                // 3. وضع صفحات المصحف
                Text(
                  'تخطيط صفحات المصحف',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<SpreadPreference>(
                  segments: [
                    for (final pref in SpreadPreference.values)
                      ButtonSegment<SpreadPreference>(
                        value: pref,
                        label: Text(pref.labelAr),
                      ),
                  ],
                  selected: {responsiveController.spreadPreference},
                  onSelectionChanged: (selection) {
                    responsiveController.setSpreadPreference(selection.first);
                  },
                ),

                const SizedBox(height: 22),

                // 4. محاكي الشاشات والأجهزة القابلة للطي للاختبار الفوري
                Text(
                  'معاينة واختبار الشاشات (موبايل / قابل للطي / تابلت / ماك بوك)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in SimulatedDevicePreset.values)
                      ChoiceChip(
                        label: Text(preset.labelAr),
                        selected: responsiveController.devicePreset == preset,
                        onSelected: (_) {
                          responsiveController.setDevicePreset(preset);
                        },
                      ),
                  ],
                ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuranFontOptionCard extends StatelessWidget {
  const _QuranFontOptionCard({
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final QuranFontFamily font;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: 0.14)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('quran_font_${font.name}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? colorScheme.primary : colorScheme.outlineVariant,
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
                  fontSize: (16 * font.sizeMultiplier).clamp(13.5, 19.0),
                  height: 1.75,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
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
                            fontSize: 12.5,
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
                      size: 18,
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
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final previewBg = switch (mode) {
      AppThemeMode.day => const Color(0xFFFFFDF6),
      AppThemeMode.night => const Color(0xFF0B0E12),
      AppThemeMode.midnight => const Color(0xFF0A0F1F),
      AppThemeMode.chromatic => const Color(0xFFF6F2EA),
      AppThemeMode.mono => const Color(0xFFF4F4F0),
    };
    final previewFg = switch (mode) {
      AppThemeMode.day => const Color(0xFF0E5A4A),
      AppThemeMode.night => const Color(0xFF4DB69E),
      AppThemeMode.midnight => const Color(0xFF00D4FF),
      AppThemeMode.chromatic => const Color(0xFF4E6E67),
      AppThemeMode.mono => const Color(0xFF2B2B28),
    };

    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: 0.14)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('theme_option_${mode.name}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? colorScheme.primary : colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: previewBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: previewFg.withValues(alpha: 0.5)),
                ),
                child: Icon(mode.icon, color: previewFg, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                mode.labelAr,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? colorScheme.primary : colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                mode.subtitleAr,
                textAlign: TextAlign.center,
                maxLines: 2,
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
