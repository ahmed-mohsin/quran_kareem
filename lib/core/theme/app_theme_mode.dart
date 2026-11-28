import 'package:flutter/material.dart';

/// أوضاع المظهر الستة الموحدة للتطبيق (النهاري، الليلي، ميدنايت، المدينة، Chromatic، و Mono)
enum AppThemeMode {
  /// الوضع النهاري: ورق مصحف كريمي دافئ مريح للقراءة في الإضاءة النهارية
  day,

  /// الوضع الليلي: داكن فحمي هادئ للقراءة المسائية
  night,

  /// وضع ميدنايت: كحلي ليلي عميق (Midnight Navy)
  midnight,

  /// وضع المدينة: الأخضر الإسلامي المستوحى من القبة الخضراء للمسجد النبوي الشريف
  madinah,

  /// وضع Chromatic (OnePlus): ألوان مخففة التشبع ودفء ورقي مريح للعين
  chromatic,

  /// وضع Mono (OnePlus): حبر إلكتروني أحادي التدرج (E-Ink) للقراءة الطويلة
  mono;

  String get labelAr {
    return switch (this) {
      AppThemeMode.day => 'نهاري',
      AppThemeMode.night => 'ليلي',
      AppThemeMode.midnight => 'ميدنايت',
      AppThemeMode.madinah => 'المدينة',
      AppThemeMode.chromatic => 'Chromatic',
      AppThemeMode.mono => 'Mono',
    };
  }

  String get subtitleAr {
    return switch (this) {
      AppThemeMode.day => 'ورق كريمي دافئ',
      AppThemeMode.night => 'داكن فحمي هادئ',
      AppThemeMode.midnight => 'كحلي ليلي عميق',
      AppThemeMode.madinah => 'ورق أبيض بأخضر القبة',
      AppThemeMode.chromatic => 'ألوان هادئة دافئة',
      AppThemeMode.mono => 'حبر إلكتروني أحادي',
    };
  }

  IconData get icon {
    return switch (this) {
      AppThemeMode.day => Icons.wb_sunny_rounded,
      AppThemeMode.night => Icons.nightlight_round,
      AppThemeMode.midnight => Icons.auto_awesome_rounded,
      AppThemeMode.madinah => Icons.mosque_rounded,
      AppThemeMode.chromatic => Icons.tonality_rounded,
      AppThemeMode.mono => Icons.filter_b_and_w_rounded,
    };
  }

  Brightness get brightness {
    return switch (this) {
      AppThemeMode.day ||
      AppThemeMode.madinah ||
      AppThemeMode.chromatic ||
      AppThemeMode.mono => Brightness.light,
      AppThemeMode.night || AppThemeMode.midnight => Brightness.dark,
    };
  }
}
