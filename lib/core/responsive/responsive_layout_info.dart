import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'foldable_info.dart';
import 'screen_type.dart';

/// النموذج الموحد لمعلومات التجاوب لكل الشاشات (موبايل، تابلت، قابل للطي، ويب، ماك بوك)
@immutable
class ResponsiveLayoutInfo {
  const ResponsiveLayoutInfo({
    required this.screenSize,
    required this.formFactor,
    required this.navigationType,
    required this.mushafSpreadMode,
    required this.foldable,
    required this.gridColumns,
    required this.horizontalPadding,
    required this.maxContentWidth,
    required this.isDesktopOrWebPlatform,
  });

  final Size screenSize;
  final DeviceFormFactor formFactor;
  final NavigationLayoutType navigationType;
  final MushafSpreadMode mushafSpreadMode;
  final FoldableInfo foldable;

  /// عدد الأعمدة المقترح لشبكات البطاقات (مثل الأذكار والفهارس)
  final int gridColumns;

  /// الهوامش الأفقية المتكيفة مع حجم الشاشة
  final double horizontalPadding;

  /// أقصى عرض للمحتوى القرائي في الشاشات فائقة العرض
  final double maxContentWidth;

  /// هل يعمل التطبيق على بيئة سطح مكتب أو متصفح ويب (لدعم اختصارات لوحة المفاتيح والماوس)
  final bool isDesktopOrWebPlatform;

  bool get isDualPage => mushafSpreadMode == MushafSpreadMode.dualPage;

  /// المسافة الفاصلة في كعب المصحف الأوسط (تراعي عرض المفصلة الحقيقية إن وجدت)
  double get bookSpineGap {
    if (!isDualPage) return 0;
    if (foldable.isVerticalSeparation) {
      return math.max(foldable.hingeWidth, 16.0);
    }
    return 2.0;
  }

  /// حساب كافة قرارات التصميم المتجاوب من أبعاد الشاشة وخصائص الجهاز
  factory ResponsiveLayoutInfo.compute({
    required Size size,
    required FoldableInfo foldable,
    required SpreadPreference spreadPreference,
    required TargetPlatform platform,
  }) {
    final width = size.width;
    final height = size.height;
    final aspectRatio = height > 0 ? width / height : 1.0;

    final isDesktopOrWebPlatform =
        kIsWeb ||
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux;

    // الأجهزة القابلة للطي المفتوحة غالباً تكون مربعة تقريباً (عرض 640-860 ونسبة قريبة من 1:1)
    final looksLikeUnfoldedSquareFoldable =
        !isDesktopOrWebPlatform &&
        width >= 640 &&
        width < 900 &&
        aspectRatio >= 0.82 &&
        aspectRatio <= 1.24;

    // 1. تحديد نوع الجهاز الدلالي (Form Factor)
    final DeviceFormFactor formFactor;
    if (foldable.isVerticalSeparation || looksLikeUnfoldedSquareFoldable) {
      formFactor = DeviceFormFactor.foldableUnfolded;
    } else if (width >= 1100) {
      formFactor = DeviceFormFactor.desktopOrWeb;
    } else if (width >= 600 && height >= 500) {
      formFactor = DeviceFormFactor.tablet;
    } else if (width >= 600 && height < 500) {
      formFactor = DeviceFormFactor.landscapePhone;
    } else {
      formFactor = DeviceFormFactor.compactPhone;
    }

    // 2. تحديد نمط شريط التنقل:
    // الأجهزة القابلة للطي المفتوحة والتابلت تستخدم شريطاً جانبياً مدمجاً على جهة البداية
    // (اليمين في الواجهة العربية RTL) بدلاً من الشريط السفلي، لتوفير الارتفاع لصفحات المصحف.
    // في وضع الكتاب نصف المفتوح يعوّض الهيكل عرض الشريط حتى يبقى كعب المصحف على المفصلة.
    final NavigationLayoutType navigationType;
    if (foldable.isVerticalSeparation) {
      navigationType = NavigationLayoutType.compactRail;
    } else if (width >= 1140 && height >= 560) {
      navigationType = NavigationLayoutType.extendedSidebar;
    } else if (width >= 600) {
      navigationType = NavigationLayoutType.compactRail;
    } else {
      navigationType = NavigationLayoutType.bottomBar;
    }

    // 3. تحديد وضع المصحف (صفحة واحدة أم صفحتان متقابلتان):
    // الصفحة الواحدة من المصحف نسبتها المثالية ~0.68، والصفحتان معاً ~1.36.
    // لذا الصفحتان تكونان مثاليتين في الأجهزة القابلة للطي المفتوحة، والتابلت الأفقي، والماك بوك، والويب العريض.
    final MushafSpreadMode autoSpreadMode;
    if (foldable.isVerticalSeparation || looksLikeUnfoldedSquareFoldable) {
      autoSpreadMode = MushafSpreadMode.dualPage;
    } else if (width >= 900 && height >= 460) {
      autoSpreadMode = MushafSpreadMode.dualPage;
    } else if (width >= 720 && aspectRatio >= 0.92 && height >= 440) {
      autoSpreadMode = MushafSpreadMode.dualPage;
    } else {
      autoSpreadMode = MushafSpreadMode.singlePage;
    }

    final mushafSpreadMode = switch (spreadPreference) {
      SpreadPreference.auto => autoSpreadMode,
      SpreadPreference.forceSingle => MushafSpreadMode.singlePage,
      SpreadPreference.forceDual => MushafSpreadMode.dualPage,
    };

    // 4. عدد الأعمدة والهوامش للشاشات الأخرى (الأذكار، الفهرس، الإعدادات)
    final int gridColumns;
    if (width >= 1280) {
      gridColumns = 3;
    } else if (width >= 680 || foldable.isVerticalSeparation) {
      gridColumns = 2;
    } else {
      gridColumns = 1;
    }

    final double horizontalPadding = switch (formFactor) {
      DeviceFormFactor.compactPhone => 14.0,
      DeviceFormFactor.landscapePhone => 20.0,
      DeviceFormFactor.foldableUnfolded => 18.0,
      DeviceFormFactor.tablet => 24.0,
      DeviceFormFactor.desktopOrWeb => 32.0,
    };

    final double maxContentWidth = switch (formFactor) {
      DeviceFormFactor.desktopOrWeb => 1360.0,
      DeviceFormFactor.tablet => 1100.0,
      _ => double.infinity,
    };

    return ResponsiveLayoutInfo(
      screenSize: size,
      formFactor: formFactor,
      navigationType: navigationType,
      mushafSpreadMode: mushafSpreadMode,
      foldable: foldable,
      gridColumns: gridColumns,
      horizontalPadding: horizontalPadding,
      maxContentWidth: maxContentWidth,
      isDesktopOrWebPlatform: isDesktopOrWebPlatform,
    );
  }
}
