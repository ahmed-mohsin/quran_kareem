import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors_extension.dart';
import 'app_theme_mode.dart';
import 'mushaf_theme_colors.dart';

/// مصنع الثيمات الثلاثة (النهاري، الليلي، وميدنايت كحلي VibeDXB)
abstract final class AppTheme {
  static const List<String> quranFontFallback = [
    'Amiri',
    'KFGQPC Uthmanic Script HAFS',
    'Al Nile',
    'Geeza Pro',
    'Noto Naskh Arabic',
    'Traditional Arabic',
    'serif',
  ];

  static const List<String> uiFontFallback = [
    'SF Arabic',
    'Geeza Pro',
    'Noto Sans Arabic',
    'Cairo',
    'sans-serif',
  ];

  static ThemeData build(AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.day => _buildTheme(
        brightness: Brightness.light,
        customColors: AppCustomColors.day,
        mushafColors: MushafThemeColors.day,
        secondary: const Color(0xFFB58932),
        onPrimary: Colors.white,
        overlayStyle: SystemUiOverlayStyle.dark,
      ),
      AppThemeMode.night => _buildTheme(
        brightness: Brightness.dark,
        customColors: AppCustomColors.night,
        mushafColors: MushafThemeColors.night,
        secondary: const Color(0xFFD4AF63),
        onPrimary: const Color(0xFF062921),
        overlayStyle: SystemUiOverlayStyle.light,
      ),
      AppThemeMode.midnight => _buildTheme(
        brightness: Brightness.dark,
        customColors: AppCustomColors.midnight,
        mushafColors: MushafThemeColors.midnight,
        secondary: const Color(0xFFFFB800),
        onPrimary: const Color(0xFF0A0F1F),
        overlayStyle: SystemUiOverlayStyle.light,
      ),
      AppThemeMode.madinah => _buildTheme(
        brightness: Brightness.light,
        customColors: AppCustomColors.madinah,
        mushafColors: MushafThemeColors.madinah,
        secondary: const Color(0xFFB58932),
        onPrimary: Colors.white,
        overlayStyle: SystemUiOverlayStyle.dark,
      ),
      AppThemeMode.chromatic => _buildTheme(
        brightness: Brightness.light,
        customColors: AppCustomColors.chromatic,
        mushafColors: MushafThemeColors.chromatic,
        secondary: const Color(0xFF9E8861),
        onPrimary: Colors.white,
        overlayStyle: SystemUiOverlayStyle.dark,
      ),
      AppThemeMode.mono => _buildTheme(
        brightness: Brightness.light,
        customColors: AppCustomColors.mono,
        mushafColors: MushafThemeColors.mono,
        secondary: const Color(0xFF5A5A54),
        onPrimary: Colors.white,
        overlayStyle: SystemUiOverlayStyle.dark,
      ),
    };
  }

  /// ثيم خاص للقوائم الجانبية وشريط التنقل (إن وُجد) فوق الثيم الحالي.
  /// في وضع المدينة: القوائم بالأخضر الداكن واللمسات الذهبية مع بقاء المحتوى فاتحاً.
  static ThemeData? navPanelThemeFor(ThemeData current) {
    if (identical(
      current.extension<AppCustomColors>(),
      AppCustomColors.madinah,
    )) {
      return _madinahNavTheme;
    }
    return null;
  }

  static final ThemeData _madinahNavTheme = _buildTheme(
    brightness: Brightness.dark,
    customColors: AppCustomColors.madinahNav,
    mushafColors: MushafThemeColors.madinah,
    secondary: const Color(0xFF7CC4B2),
    onPrimary: const Color(0xFF083A30),
    overlayStyle: SystemUiOverlayStyle.light,
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AppCustomColors customColors,
    required MushafThemeColors mushafColors,
    required Color secondary,
    required Color onPrimary,
    required SystemUiOverlayStyle overlayStyle,
  }) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: customColors.navActive,
      onPrimary: onPrimary,
      secondary: secondary,
      onSecondary: brightness == Brightness.light ? Colors.white : Colors.black,
      error: const Color(0xFFF04438),
      onError: Colors.white,
      surface: customColors.cardBg,
      onSurface: customColors.textPrimary,
      onSurfaceVariant: customColors.textSecondary,
      surfaceContainerHighest: customColors.cardElevatedBg,
      outline: customColors.cardBorder,
      outlineVariant: customColors.divider,
    );

    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: customColors.scaffoldBg,
      fontFamilyFallback: uiFontFallback,
      extensions: [customColors, mushafColors],
    );

    return baseTheme.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: customColors.cardBg.withValues(alpha: 0.94),
        foregroundColor: customColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyle,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: customColors.bottomNavBg,
        indicatorColor: customColors.pillBg,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? customColors.navActive : customColors.navInactive,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? customColors.navActive : customColors.navInactive,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 12,
            fontFamilyFallback: uiFontFallback,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: customColors.bottomNavBg,
        indicatorColor: customColors.pillBg,
        selectedIconTheme: IconThemeData(color: customColors.navActive),
        unselectedIconTheme: IconThemeData(color: customColors.navInactive),
        selectedLabelTextStyle: TextStyle(
          color: customColors.navActive,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          fontFamilyFallback: uiFontFallback,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: customColors.navInactive,
          fontWeight: FontWeight.w500,
          fontSize: 13,
          fontFamilyFallback: uiFontFallback,
        ),
      ),
      chipTheme: baseTheme.chipTheme.copyWith(
        backgroundColor: customColors.chipBg,
        selectedColor: customColors.pillBg,
        side: BorderSide(color: customColors.cardBorder),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: customColors.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: customColors.cardBorder),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: customColors.cardBg,
        modalBackgroundColor: customColors.cardBg,
      ),
      cardTheme: CardThemeData(
        color: customColors.cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: customColors.cardBorder),
        ),
      ),
      dividerTheme: DividerThemeData(color: customColors.divider, thickness: 1),
    );
  }
}
