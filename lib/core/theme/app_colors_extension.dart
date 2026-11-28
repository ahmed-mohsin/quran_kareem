import 'package:flutter/material.dart';

/// ألوان الواجهة الدلالية المتكيفة مع الثيمات الخمسة (النهاري، الليلي، ميدنايت، Chromatic، Mono)
@immutable
class AppCustomColors extends ThemeExtension<AppCustomColors> {
  const AppCustomColors({
    required this.scaffoldBg,
    required this.cardBg,
    required this.cardElevatedBg,
    required this.cardBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.bottomNavBg,
    required this.navActive,
    required this.navInactive,
    required this.headerTitle,
    required this.headerBorder,
    required this.pillBg,
    required this.divider,
    required this.shadowColor,
    required this.iconMuted,
    required this.chipBg,
  });

  final Color scaffoldBg;
  final Color cardBg;
  final Color cardElevatedBg;
  final Color cardBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color bottomNavBg;
  final Color navActive;
  final Color navInactive;
  final Color headerTitle;
  final Color headerBorder;
  final Color pillBg;
  final Color divider;
  final Color shadowColor;
  final Color iconMuted;
  final Color chipBg;

  /// الوضع النهاري (ورق كريمي دافئ مريح للقراءة)
  static const day = AppCustomColors(
    scaffoldBg: Color(0xFFF3ECE0),
    cardBg: Color(0xFFFFFCF5),
    cardElevatedBg: Color(0xFFF7F0DF),
    cardBorder: Color(0xFFD5C6AA),
    textPrimary: Color(0xFF1D1914),
    textSecondary: Color(0xFF5D5447),
    textMuted: Color(0xFF8B8070),
    bottomNavBg: Color(0xFFFAF5EA),
    navActive: Color(0xFF0E5A4A),
    navInactive: Color(0xFF6E6558),
    headerTitle: Color(0xFF0E5A4A),
    headerBorder: Color(0x330E5A4A),
    pillBg: Color(0xFFE7DFCE),
    divider: Color(0xFFDCD0B8),
    shadowColor: Color(0x181D1914),
    iconMuted: Color(0xFF8B8070),
    chipBg: Color(0xFFECE4D3),
  );

  /// الوضع الليلي الداكن الهادئ (فحمي داكن مريح للعين في الظلام)
  static const night = AppCustomColors(
    scaffoldBg: Color(0xFF0B0E12),
    cardBg: Color(0xFF131820),
    cardElevatedBg: Color(0xFF1B222C),
    cardBorder: Color(0xFF26303D),
    textPrimary: Color(0xFFEAE3D5),
    textSecondary: Color(0xFFA0AEBE),
    textMuted: Color(0xFF6C7A89),
    bottomNavBg: Color(0xFF10151C),
    navActive: Color(0xFF4DB69E),
    navInactive: Color(0xFF7D8B9B),
    headerTitle: Color(0xFFEAE3D5),
    headerBorder: Color(0x334DB69E),
    pillBg: Color(0xFF1A2629),
    divider: Color(0xFF1E2631),
    shadowColor: Color(0x66000000),
    iconMuted: Color(0xFF6C7A89),
    chipBg: Color(0xFF18202A),
  );

  /// وضع ميدنايت (Midnight Navy المستخرج من نظام ألوان VibeDXB)
  static const midnight = AppCustomColors(
    scaffoldBg: Color(0xFF0A0F1F),
    cardBg: Color(0xFF12192E),
    cardElevatedBg: Color(0xFF1A233E),
    cardBorder: Color(0xFF232F4D),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
    bottomNavBg: Color(0xFF161A29),
    navActive: Color(0xFF00D4FF),
    navInactive: Color(0xFFA3BAD6),
    headerTitle: Color(0xFFC9F6FF),
    headerBorder: Color(0x4D1F3A93),
    pillBg: Color(0xFF162442),
    divider: Color(0xFF1E293B),
    shadowColor: Color(0x4D000000),
    iconMuted: Color(0xFF64748B),
    chipBg: Color(0xFF18223C),
  );

  /// وضع المدينة: نفس بنية النهاري (الأجزاء البيضاء تبقى بيضاء) مع درجات أخضر القبة بدل البيج
  static const madinah = AppCustomColors(
    scaffoldBg: Color(0xFFE6F0EC),
    cardBg: Color(0xFFFFFCF5),
    cardElevatedBg: Color(0xFFEAF3EF),
    cardBorder: Color(0xFFA9CBBF),
    textPrimary: Color(0xFF10201B),
    textSecondary: Color(0xFF3F5A52),
    textMuted: Color(0xFF6E8A82),
    bottomNavBg: Color(0xFFF1F7F4),
    navActive: Color(0xFF0E5A4A),
    navInactive: Color(0xFF5B7A71),
    headerTitle: Color(0xFF0E5A4A),
    headerBorder: Color(0x330E5A4A),
    pillBg: Color(0xFFD3E6DE),
    divider: Color(0xFFC5DDD3),
    shadowColor: Color(0x180E2A22),
    iconMuted: Color(0xFF6E8A82),
    chipBg: Color(0xFFDCEBE5),
  );

  /// ألوان القوائم الجانبية وشريط التنقل في وضع المدينة (أخضر داكن بلمسات ذهبية)
  static const madinahNav = AppCustomColors(
    scaffoldBg: Color(0xFF083A30),
    cardBg: Color(0xFF0E5A4A),
    cardElevatedBg: Color(0xFF136B58),
    cardBorder: Color(0xFF2E8571),
    textPrimary: Color(0xFFF4F8F7),
    textSecondary: Color(0xFFBFDCD4),
    textMuted: Color(0xFF8DB8AD),
    bottomNavBg: Color(0xFF0B4A3D),
    navActive: Color(0xFFE5BE5C),
    navInactive: Color(0xFFA3CCC2),
    headerTitle: Color(0xFFF6E1A1),
    headerBorder: Color(0x4DE5BE5C),
    pillBg: Color(0xFF157060),
    divider: Color(0xFF1C6D5B),
    shadowColor: Color(0x66041F19),
    iconMuted: Color(0xFF8DB8AD),
    chipBg: Color(0xFF116352),
  );

  /// وضع Chromatic (OnePlus): ألوان هادئة دافئة منخفضة التشبع مريحة للعين
  static const chromatic = AppCustomColors(
    scaffoldBg: Color(0xFFEBE5DA),
    cardBg: Color(0xFFF6F2EA),
    cardElevatedBg: Color(0xFFECE6DC),
    cardBorder: Color(0xFFCFC5B4),
    textPrimary: Color(0xFF2A2622),
    textSecondary: Color(0xFF6B645B),
    textMuted: Color(0xFF8E867B),
    bottomNavBg: Color(0xFFF2EDE4),
    navActive: Color(0xFF4E6E67),
    navInactive: Color(0xFF7B746B),
    headerTitle: Color(0xFF4E6E67),
    headerBorder: Color(0x334E6E67),
    pillBg: Color(0xFFE7E0D3),
    divider: Color(0xFFDCD4C5),
    shadowColor: Color(0x1A2A2622),
    iconMuted: Color(0xFF8E867B),
    chipBg: Color(0xFFEDE7DC),
  );

  /// وضع Mono (OnePlus): حبر إلكتروني أحادي التدرج (E-Ink)
  static const mono = AppCustomColors(
    scaffoldBg: Color(0xFFE6E6E2),
    cardBg: Color(0xFFF4F4F0),
    cardElevatedBg: Color(0xFFEAEAE5),
    cardBorder: Color(0xFFBFBFB8),
    textPrimary: Color(0xFF141413),
    textSecondary: Color(0xFF52524D),
    textMuted: Color(0xFF7B7B75),
    bottomNavBg: Color(0xFFEFEFEB),
    navActive: Color(0xFF2B2B28),
    navInactive: Color(0xFF6A6A64),
    headerTitle: Color(0xFF141413),
    headerBorder: Color(0x332B2B28),
    pillBg: Color(0xFFE4E4DE),
    divider: Color(0xFFD4D4CE),
    shadowColor: Color(0x1E000000),
    iconMuted: Color(0xFF7B7B75),
    chipBg: Color(0xFFE9E9E4),
  );

  @override
  AppCustomColors copyWith({
    Color? scaffoldBg,
    Color? cardBg,
    Color? cardElevatedBg,
    Color? cardBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? bottomNavBg,
    Color? navActive,
    Color? navInactive,
    Color? headerTitle,
    Color? headerBorder,
    Color? pillBg,
    Color? divider,
    Color? shadowColor,
    Color? iconMuted,
    Color? chipBg,
  }) {
    return AppCustomColors(
      scaffoldBg: scaffoldBg ?? this.scaffoldBg,
      cardBg: cardBg ?? this.cardBg,
      cardElevatedBg: cardElevatedBg ?? this.cardElevatedBg,
      cardBorder: cardBorder ?? this.cardBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      bottomNavBg: bottomNavBg ?? this.bottomNavBg,
      navActive: navActive ?? this.navActive,
      navInactive: navInactive ?? this.navInactive,
      headerTitle: headerTitle ?? this.headerTitle,
      headerBorder: headerBorder ?? this.headerBorder,
      pillBg: pillBg ?? this.pillBg,
      divider: divider ?? this.divider,
      shadowColor: shadowColor ?? this.shadowColor,
      iconMuted: iconMuted ?? this.iconMuted,
      chipBg: chipBg ?? this.chipBg,
    );
  }

  @override
  AppCustomColors lerp(ThemeExtension<AppCustomColors>? other, double t) {
    if (other is! AppCustomColors) return this;
    return AppCustomColors(
      scaffoldBg: Color.lerp(scaffoldBg, other.scaffoldBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      cardElevatedBg: Color.lerp(cardElevatedBg, other.cardElevatedBg, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      bottomNavBg: Color.lerp(bottomNavBg, other.bottomNavBg, t)!,
      navActive: Color.lerp(navActive, other.navActive, t)!,
      navInactive: Color.lerp(navInactive, other.navInactive, t)!,
      headerTitle: Color.lerp(headerTitle, other.headerTitle, t)!,
      headerBorder: Color.lerp(headerBorder, other.headerBorder, t)!,
      pillBg: Color.lerp(pillBg, other.pillBg, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      iconMuted: Color.lerp(iconMuted, other.iconMuted, t)!,
      chipBg: Color.lerp(chipBg, other.chipBg, t)!,
    );
  }
}

/// امتداد مختصر للوصول المباشر إلى `context.colors` في أي مكان بالتطبيق
extension ThemeHelper on BuildContext {
  AppCustomColors get colors =>
      Theme.of(this).extension<AppCustomColors>() ?? AppCustomColors.midnight;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}
