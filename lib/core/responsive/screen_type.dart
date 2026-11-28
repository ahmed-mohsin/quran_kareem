import 'package:flutter/material.dart';

/// التصنيف الدلالي لشكل الجهاز / النافذة الحالية
enum DeviceFormFactor {
  /// شاشة موبايل رأسية مدمجة
  compactPhone,

  /// شاشة موبايل بالوضع الأفقي (ارتفاع محدود)
  landscapePhone,

  /// جهاز قابل للطي في وضع الفتح (كتاب أو مسطح)
  foldableUnfolded,

  /// تابلت / آيباد (متوسط إلى كبير)
  tablet,

  /// شاشات سطح المكتب (ماك بوك) أو متصفح الويب العريض
  desktopOrWeb;

  String get labelAr {
    return switch (this) {
      DeviceFormFactor.compactPhone => 'موبايل',
      DeviceFormFactor.landscapePhone => 'موبايل أفقي',
      DeviceFormFactor.foldableUnfolded => 'جهاز قابل للطي',
      DeviceFormFactor.tablet => 'تابلت',
      DeviceFormFactor.desktopOrWeb => 'ماك بوك / ويب عريض',
    };
  }

  IconData get icon {
    return switch (this) {
      DeviceFormFactor.compactPhone => Icons.smartphone_rounded,
      DeviceFormFactor.landscapePhone => Icons.stay_current_landscape_rounded,
      DeviceFormFactor.foldableUnfolded => Icons.menu_book_rounded,
      DeviceFormFactor.tablet => Icons.tablet_mac_rounded,
      DeviceFormFactor.desktopOrWeb => Icons.laptop_mac_rounded,
    };
  }
}

/// نمط شريط التنقل المتكيف مع حجم الشاشة والمفصلة
enum NavigationLayoutType {
  /// شريط تنقل سفلي (للموبايل الرأسي والأجهزة ذات المفصلة العمودية لمحاذاة كعب المصحف مع المفصلة)
  bottomBar,

  /// شريط جانبي مدمج بالأيقونات (للتابلت والموبايل الأفقي)
  compactRail,

  /// قائمة جانبية كاملة (للماك بوك والويب العريض)
  extendedSidebar,
}

/// وضع عرض صفحات المصحف الشريف
enum MushafSpreadMode {
  /// صفحة واحدة مع تقليب الورق
  singlePage,

  /// صفحتان متقابلتان (اليمين فردية واليسار زوجية) مع تقليب الورق عبر الكعب الأوسط
  dualPage;

  String get labelAr {
    return switch (this) {
      MushafSpreadMode.singlePage => 'صفحة واحدة',
      MushafSpreadMode.dualPage => 'صفحتان متقابلتان',
    };
  }
}

/// تفضيل المستخدم لوضع الصفحات (تلقائي ذكي أو إجبار وضع معين)
enum SpreadPreference {
  auto,
  forceSingle,
  forceDual;

  String get labelAr {
    return switch (this) {
      SpreadPreference.auto => 'تلقائي',
      SpreadPreference.forceSingle => 'صفحة واحدة',
      SpreadPreference.forceDual => 'صفحتان',
    };
  }
}

/// أوضاع محاكاة مدمجة لاختبار كل الشاشات والأجهزة القابلة للطي مباشرة من أي جهاز
enum SimulatedDevicePreset {
  /// استخدام أبعاد الشاشة الفعلية وخصائص الهاردوير الحقيقية
  realDevice,

  /// موبايل قياسي (iPhone / Android)
  mobilePortrait,

  /// جهاز قابل للطي مفتوح مع مفصلة عمودية بالمنتصف (Galaxy Z Fold / Pixel Fold)
  foldableBook,

  /// تابلت / آيباد بالوضع الأفقي
  tabletLandscape,

  /// شاشة ماك بوك / ويب عريضة
  macbookWide;

  String get labelAr {
    return switch (this) {
      SimulatedDevicePreset.realDevice => 'الشاشة الفعلية (تلقائي)',
      SimulatedDevicePreset.mobilePortrait => 'موبايل (صفحة واحدة)',
      SimulatedDevicePreset.foldableBook => 'قابل للطي مفتوح (مفصلة + صفحتان)',
      SimulatedDevicePreset.tabletLandscape => 'تابلت أفقي (صفحتان)',
      SimulatedDevicePreset.macbookWide => 'ماك بوك / ويب عريض',
    };
  }

  Size? get simulatedSize {
    return switch (this) {
      SimulatedDevicePreset.realDevice => null,
      SimulatedDevicePreset.mobilePortrait => const Size(393, 844),
      SimulatedDevicePreset.foldableBook => const Size(768, 840),
      SimulatedDevicePreset.tabletLandscape => const Size(1120, 800),
      SimulatedDevicePreset.macbookWide => const Size(1400, 880),
    };
  }

  bool get simulatesVerticalHinge =>
      this == SimulatedDevicePreset.foldableBook;
}
