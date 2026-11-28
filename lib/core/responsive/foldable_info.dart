import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

/// معلومات مفصلة الأجهزة القابلة للطي (Hinge / Fold Posture)
@immutable
class FoldableInfo {
  const FoldableInfo({
    required this.hasFoldOrHinge,
    required this.isVerticalSeparation,
    required this.isHorizontalSeparation,
    required this.isHalfOpenedBookPosture,
    this.featureBounds,
  });

  static const none = FoldableInfo(
    hasFoldOrHinge: false,
    isVerticalSeparation: false,
    isHorizontalSeparation: false,
    isHalfOpenedBookPosture: false,
  );

  /// هل يحتوي الجهاز على طيّة (Fold) أو مفصلة (Hinge) فعالة
  final bool hasFoldOrHinge;

  /// مفصلة عمودية تقسم الشاشة إلى نصف أيمن ونصف أيسر (مثالية لعرض صفحتين من المصحف)
  final bool isVerticalSeparation;

  /// مفصلة أفقية تقسم الشاشة إلى نصف علوي وسفلي (وضع الطاولة Tabletop)
  final bool isHorizontalSeparation;

  /// هل الجهاز مثني جزئياً كالكتاب المفتوح (Half-Opened)
  final bool isHalfOpenedBookPosture;

  /// إحداثيات منطقة المفصلة أو الطيّة على الشاشة
  final Rect? featureBounds;

  /// عرض الفاصل الأوسط الناتج عن المفصلة (أو 0 إن لم توجد)
  double get hingeWidth =>
      isVerticalSeparation ? (featureBounds?.width ?? 0.0) : 0.0;

  /// استخراج بيانات المفصلة من خصائص الشاشة الفعلية في فلاتر
  factory FoldableInfo.fromDisplayFeatures(
    List<DisplayFeature> features,
    Size screenSize,
  ) {
    for (final feature in features) {
      final isFoldOrHinge =
          feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (!isFoldOrHinge) continue;

      final bounds = feature.bounds;
      // المفصلة العمودية تمتد على كامل الارتفاع تقريباً
      final spansHeight = bounds.height >= screenSize.height * 0.75;
      // المفصلة الأفقية تمتد على كامل العرض تقريباً
      final spansWidth = bounds.width >= screenSize.width * 0.75;

      final isHalfOpened =
          feature.state == DisplayFeatureState.postureHalfOpened;
      final isPhysicalHinge = feature.type == DisplayFeatureType.hinge;

      // نعتبر التقسيم فعالاً إذا كانت مفصلة فيزيائية أو طيّة في وضع نصف مفتوح أو مسطحة مربعة
      if (spansHeight &&
          (isPhysicalHinge ||
              isHalfOpened ||
              bounds.width > 0 ||
              screenSize.shortestSide >= 600)) {
        return FoldableInfo(
          hasFoldOrHinge: true,
          isVerticalSeparation: true,
          isHorizontalSeparation: false,
          isHalfOpenedBookPosture: isHalfOpened,
          featureBounds: bounds,
        );
      }

      if (spansWidth && (isPhysicalHinge || isHalfOpened)) {
        return FoldableInfo(
          hasFoldOrHinge: true,
          isVerticalSeparation: false,
          isHorizontalSeparation: true,
          isHalfOpenedBookPosture: isHalfOpened,
          featureBounds: bounds,
        );
      }
    }

    return FoldableInfo.none;
  }

  /// إنشاء مفصلة افتراضية لأغراض المعاينة والاختبار على الماك بوك والويب
  factory FoldableInfo.simulatedVerticalBook(Size screenSize) {
    const simulatedHingeWidth = 14.0;
    final left = (screenSize.width - simulatedHingeWidth) / 2;
    return FoldableInfo(
      hasFoldOrHinge: true,
      isVerticalSeparation: true,
      isHorizontalSeparation: false,
      // نحاكي جهازاً مفتوحاً بالكامل (مسطحاً) وهو الاستخدام الأشيع
      isHalfOpenedBookPosture: false,
      featureBounds: Rect.fromLTWH(
        left,
        0,
        simulatedHingeWidth,
        screenSize.height,
      ),
    );
  }
}
