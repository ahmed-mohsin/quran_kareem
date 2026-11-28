import 'package:flutter/material.dart';

/// امتداد ألوان مخصص لورق المصحف، الزخارف، الظلال، وبطاقات الأذكار
/// يدعم التحويل السلس (lerp) بين النهاري والليلي والميدنايت.
@immutable
class MushafThemeColors extends ThemeExtension<MushafThemeColors> {
  const MushafThemeColors({
    required this.paperBackground,
    required this.paperSecondaryBackground,
    required this.ornamentPrimary,
    required this.ornamentGold,
    required this.frameBorder,
    required this.verseText,
    required this.verseNumberBadge,
    required this.surahHeaderFill,
    required this.spineShadowColor,
    required this.deskBackdrop,
    required this.cardSurface,
  });

  final Color paperBackground;
  final Color paperSecondaryBackground;
  final Color ornamentPrimary;
  final Color ornamentGold;
  final Color frameBorder;
  final Color verseText;
  final Color verseNumberBadge;
  final Color surahHeaderFill;
  final Color spineShadowColor;
  final Color deskBackdrop;
  final Color cardSurface;

  /// الوضع النهاري (ورق مصحف المدينة الكريمي الدافئ)
  static const day = MushafThemeColors(
    paperBackground: Color(0xFFFFFDF6),
    paperSecondaryBackground: Color(0xFFF7F0DF),
    ornamentPrimary: Color(0xFF0E5A4A),
    ornamentGold: Color(0xFFC2963E),
    frameBorder: Color(0xFFD6BE8A),
    verseText: Color(0xFF1D1914),
    verseNumberBadge: Color(0xFF0E5A4A),
    surahHeaderFill: Color(0xFFF3E9D2),
    spineShadowColor: Color(0x403E2E14),
    deskBackdrop: Color(0xFFEDE6D8),
    cardSurface: Color(0xFFFFFCF5),
  );

  /// الوضع الليلي (داكن فحمي هادئ للعين)
  static const night = MushafThemeColors(
    paperBackground: Color(0xFF131820),
    paperSecondaryBackground: Color(0xFF1B222C),
    ornamentPrimary: Color(0xFF4DB69E),
    ornamentGold: Color(0xFFD4AF63),
    frameBorder: Color(0xFF26303D),
    verseText: Color(0xFFEAE3D5),
    verseNumberBadge: Color(0xFF4DB69E),
    surahHeaderFill: Color(0xFF1A232E),
    spineShadowColor: Color(0x80000000),
    deskBackdrop: Color(0xFF0B0E12),
    cardSurface: Color(0xFF131820),
  );

  /// وضع ميدنايت (Midnight Navy من نظام ألوان VibeDXB)
  static const midnight = MushafThemeColors(
    paperBackground: Color(0xFF12192E), // cardBg / darkSurface
    paperSecondaryBackground: Color(0xFF1A233E), // cardElevatedBg
    ornamentPrimary: Color(0xFF00D4FF), // electricCyan
    ornamentGold: Color(0xFFFFB800), // onboardingGold
    frameBorder: Color(0xFF232F4D), // cardBorder
    verseText: Color(0xFFF8FAFC), // textPrimary
    verseNumberBadge: Color(0xFF00D4FF), // electricCyan
    surahHeaderFill: Color(0xFF162442), // pillBg
    spineShadowColor: Color(0x8A040712),
    deskBackdrop: Color(0xFF0A0F1F), // midnightNavy
    cardSurface: Color(0xFF12192E), // cardBg
  );

  /// وضع المدينة: ورق أبيض كالنهاري مع إطار وزخارف بدرجات أخضر القبة ولمسات ذهبية
  static const madinah = MushafThemeColors(
    paperBackground: Color(0xFFFFFDF6),
    paperSecondaryBackground: Color(0xFFEEF5F1),
    ornamentPrimary: Color(0xFF0E5A4A),
    ornamentGold: Color(0xFFC2963E),
    frameBorder: Color(0xFF8FBFAE),
    verseText: Color(0xFF1D1914),
    verseNumberBadge: Color(0xFF0E5A4A),
    surahHeaderFill: Color(0xFFE0EEE8),
    spineShadowColor: Color(0x40102E26),
    deskBackdrop: Color(0xFFDFECE6),
    cardSurface: Color(0xFFFFFCF5),
  );

  /// وضع Chromatic (OnePlus): ورق دافئ بألوان ناعمة غير مشبعة
  static const chromatic = MushafThemeColors(
    paperBackground: Color(0xFFF6F2EA),
    paperSecondaryBackground: Color(0xFFECE6DC),
    ornamentPrimary: Color(0xFF4E6E67),
    ornamentGold: Color(0xFF9E8861),
    frameBorder: Color(0xFFCFC5B4),
    verseText: Color(0xFF2A2622),
    verseNumberBadge: Color(0xFF4E6E67),
    surahHeaderFill: Color(0xFFE7E0D3),
    spineShadowColor: Color(0x333A3226),
    deskBackdrop: Color(0xFFEBE5DA),
    cardSurface: Color(0xFFF6F2EA),
  );

  /// وضع Mono (OnePlus): ورق حبر إلكتروني أحادي التدرج (E-Ink)
  static const mono = MushafThemeColors(
    paperBackground: Color(0xFFF4F4F0),
    paperSecondaryBackground: Color(0xFFEAEAE5),
    ornamentPrimary: Color(0xFF2B2B28),
    ornamentGold: Color(0xFF5A5A54),
    frameBorder: Color(0xFFBFBFB8),
    verseText: Color(0xFF141413),
    verseNumberBadge: Color(0xFF2B2B28),
    surahHeaderFill: Color(0xFFE4E4DE),
    spineShadowColor: Color(0x33000000),
    deskBackdrop: Color(0xFFE6E6E2),
    cardSurface: Color(0xFFF4F4F0),
  );

  static MushafThemeColors of(BuildContext context) {
    return Theme.of(context).extension<MushafThemeColors>() ?? day;
  }

  @override
  MushafThemeColors copyWith({
    Color? paperBackground,
    Color? paperSecondaryBackground,
    Color? ornamentPrimary,
    Color? ornamentGold,
    Color? frameBorder,
    Color? verseText,
    Color? verseNumberBadge,
    Color? surahHeaderFill,
    Color? spineShadowColor,
    Color? deskBackdrop,
    Color? cardSurface,
  }) {
    return MushafThemeColors(
      paperBackground: paperBackground ?? this.paperBackground,
      paperSecondaryBackground:
          paperSecondaryBackground ?? this.paperSecondaryBackground,
      ornamentPrimary: ornamentPrimary ?? this.ornamentPrimary,
      ornamentGold: ornamentGold ?? this.ornamentGold,
      frameBorder: frameBorder ?? this.frameBorder,
      verseText: verseText ?? this.verseText,
      verseNumberBadge: verseNumberBadge ?? this.verseNumberBadge,
      surahHeaderFill: surahHeaderFill ?? this.surahHeaderFill,
      spineShadowColor: spineShadowColor ?? this.spineShadowColor,
      deskBackdrop: deskBackdrop ?? this.deskBackdrop,
      cardSurface: cardSurface ?? this.cardSurface,
    );
  }

  @override
  MushafThemeColors lerp(ThemeExtension<MushafThemeColors>? other, double t) {
    if (other is! MushafThemeColors) return this;
    return MushafThemeColors(
      paperBackground: Color.lerp(paperBackground, other.paperBackground, t)!,
      paperSecondaryBackground: Color.lerp(
        paperSecondaryBackground,
        other.paperSecondaryBackground,
        t,
      )!,
      ornamentPrimary: Color.lerp(ornamentPrimary, other.ornamentPrimary, t)!,
      ornamentGold: Color.lerp(ornamentGold, other.ornamentGold, t)!,
      frameBorder: Color.lerp(frameBorder, other.frameBorder, t)!,
      verseText: Color.lerp(verseText, other.verseText, t)!,
      verseNumberBadge: Color.lerp(
        verseNumberBadge,
        other.verseNumberBadge,
        t,
      )!,
      surahHeaderFill: Color.lerp(surahHeaderFill, other.surahHeaderFill, t)!,
      spineShadowColor: Color.lerp(
        spineShadowColor,
        other.spineShadowColor,
        t,
      )!,
      deskBackdrop: Color.lerp(deskBackdrop, other.deskBackdrop, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
    );
  }
}
