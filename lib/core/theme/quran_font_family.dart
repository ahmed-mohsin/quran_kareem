import 'package:flutter/material.dart';

import 'app_theme.dart';

/// أشهر الخطوط التي كُتب وطُبع بها المصحف الشريف عبر العالم الإسلامي
enum QuranFontFamily {
  /// خط حفص العثماني - مجمع الملك فهد لطباعة المصحف الشريف (المدينة المنورة)
  uthmanicHafs(
    fontFamily: 'UthmanicHafs',
    labelAr: 'حفص العثماني',
    originAr: 'مصحف المدينة المنورة',
    sizeMultiplier: 1.0,
    lineHeight: 2.02,
  ),

  /// خط المصحف المصري الكلاسيكي (طابع الشمرلي)
  alMushafShamarlyStyle(
    fontFamily: 'AlMushaf',
    labelAr: 'المصحف (طابع الشمرلي)',
    originAr: 'خط المصحف المصري الكلاسيكي',
    sizeMultiplier: 1.02,
    lineHeight: 2.08,
  ),

  /// خط مصحف مطبعة بولاق (الأميري القرآني)
  amiriQuran(
    fontFamily: 'AmiriQuran',
    labelAr: 'الأميري القرآني',
    originAr: 'مصحف مطبعة بولاق',
    sizeMultiplier: 0.94,
    lineHeight: 2.15,
  ),

  /// خط المصحف التقليدي (Me Quran)
  meQuran(
    fontFamily: 'MeQuran',
    labelAr: 'خط المصحف (Me Quran)',
    originAr: 'نسخ مصحفي تقليدي',
    sizeMultiplier: 0.96,
    lineHeight: 2.10,
  ),

  /// خط مصحف ورش - مجمع الملك فهد (المصحف المغاربي)
  uthmanicWarsh(
    fontFamily: 'UthmanicWarsh',
    labelAr: 'خط مصحف ورش',
    originAr: 'المصحف المغاربي',
    sizeMultiplier: 1.0,
    lineHeight: 2.02,
  ),

  /// خط شهرزاد الجديد - النسخ الكلاسيكي الواضح من SIL
  scheherazadeNew(
    fontFamily: 'ScheherazadeNew',
    labelAr: 'شهرزاد النسخ',
    originAr: 'النسخ الكلاسيكي',
    sizeMultiplier: 1.06,
    lineHeight: 1.95,
  ),

  /// خط لطيف - الرسم الهندي والباكستاني (Indo-Pak Nastaliq/Naskh)
  lateefIndoPak(
    fontFamily: 'Lateef',
    labelAr: 'المصحف الهندي',
    originAr: 'رسم إندوباك (لطيف)',
    sizeMultiplier: 1.12,
    lineHeight: 1.88,
  ),

  /// خط نوتو نسخ عربي - النسخ العصري الواضح للشاشات عالية الدقة
  notoNaskh(
    fontFamily: 'NotoNaskhArabic',
    labelAr: 'نوتو نسخ',
    originAr: 'النسخ العصري',
    sizeMultiplier: 0.94,
    lineHeight: 1.92,
  );

  const QuranFontFamily({
    required this.fontFamily,
    required this.labelAr,
    required this.originAr,
    required this.sizeMultiplier,
    required this.lineHeight,
  });

  final String fontFamily;
  final String labelAr;
  final String originAr;
  final double sizeMultiplier;
  final double lineHeight;

  TextStyle textStyle({
    required Color color,
    required double fontSize,
    FontWeight? fontWeight,
    Color? backgroundColor,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: AppTheme.quranFontFallback,
      color: color,
      fontSize: fontSize * sizeMultiplier,
      height: lineHeight,
      fontWeight: fontWeight,
      backgroundColor: backgroundColor,
    );
  }
}
