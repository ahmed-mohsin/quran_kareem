import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/quran_font_family.dart';
import '../../../../core/utils/share_service.dart';
import '../../data/sample_mushaf_pages.dart';

/// بطاقة الآية القرآنية الفاخرة المصممة للمشاركة كصورة:
/// - خلفية رصاصية متدرجة بنقوش إسلامية هندسية دقيقة (نجوم ثمانية وزخارف جيريه)
/// - برواز إسلامي مزخرف بزوايا مقوّسة ونجوم ركنية وتاج قوسي علوي وسفلي
/// - كتابة خضراء زمردية واضحة بالخط القرآني مع اسم السورة ورقم الآية فقط بتنسيق راقٍ
class AyahShareCard extends StatelessWidget {
  const AyahShareCard({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.ayahText,
    required this.pageNumber,
    required this.quranFont,
  });

  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String ayahText;
  final int pageNumber;
  final QuranFontFamily quranFont;

  // لوحة ألوان فاخرة: رصاصي حجري متدرج + نقوش هادئة + برواز إسلامي أخضر زمردي + كتابة خضراء
  static const Color _greyCenter = Color(0xFFECEFF2);
  static const Color _greyMid = Color(0xFFDFE4E9);
  static const Color _greyEdge = Color(0xFFCFD6DD);
  static const Color _greenDeep = Color(0xFF084739);
  static const Color _greenPrimary = Color(0xFF0E5A4A);
  static const Color _greenSoft = Color(0xFF2B6F5F);
  static const Color _greenBorderLight = Color(0xFF6B8E85);
  static const Color _patternPrimary = Color(0x1E0D5444);
  static const Color _patternSecondary = Color(0x1E5E6D77);

  double _computeAyahFontSize() {
    final len = ayahText.length;
    if (len <= 55) return 27.0;
    if (len <= 115) return 23.5;
    if (len <= 210) return 20.5;
    if (len <= 360) return 17.8;
    if (len <= 600) return 15.6;
    return 13.8;
  }

  @override
  Widget build(BuildContext context) {
    final displayText = quranFont == QuranFontFamily.uthmanicWarsh
        ? ayahText.replaceAll('\u0671', '\u0627')
        : ayahText;
    final baseFontSize = _computeAyahFontSize();
    final effectiveFontSize = (baseFontSize * quranFont.sizeMultiplier).clamp(
      13.2,
      30.0,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 370),
          child: CustomPaint(
            painter: const _IslamicArabesqueBackgroundPainter(
              centerColor: _greyCenter,
              midColor: _greyMid,
              edgeColor: _greyEdge,
              primaryPatternColor: _patternPrimary,
              secondaryPatternColor: _patternSecondary,
            ),
            foregroundPainter: const _IslamicManuscriptFramePainter(
              outerColor: _greenPrimary,
              innerColor: _greenBorderLight,
              accentColor: _greenDeep,
              paperColor: _greyCenter,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(34, 42, 34, 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. شعار زخرفي إسلامي علوي دقيق يمهّد لنص الآية
                  const Center(
                    child: _TopArabesqueCrest(
                      primaryColor: _greenPrimary,
                      accentColor: _greenSoft,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 2. نص الآية بالكتابة الخضراء الزمردية والخط القرآني مع علامة رقم الآية
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontFamily: quranFont.fontFamily,
                          fontFamilyFallback: AppTheme.quranFontFallback,
                          fontSize: effectiveFontSize,
                          height: math.max(quranFont.lineHeight, 1.92),
                          color: _greenDeep,
                          fontWeight: FontWeight.w400,
                          shadows: const [
                            Shadow(
                              color: Color(0x99FFFFFF),
                              offset: Offset(0, 0.8),
                              blurRadius: 0.5,
                            ),
                          ],
                        ),
                        children: [
                          TextSpan(text: '$displayText '),
                          TextSpan(
                            text: '﴿${toArabicDigits(ayahNumber)}﴾',
                            style: TextStyle(
                              color: _greenPrimary,
                              fontSize: effectiveFontSize * 0.88,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      textDirection: TextDirection.rtl,
                      textAlign: ayahText.length <= 240
                          ? TextAlign.center
                          : TextAlign.justify,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 3. فاصل زخرفي عربي انسيابي
                  const _ArabesqueFlourishDivider(color: _greenPrimary),

                  const SizedBox(height: 16),

                  // 4. شريط اسم السورة ورقم الآية فقط داخل خرطوشة إسلامية أنيقة
                  Center(
                    child: CustomPaint(
                      painter: const _PointedCartouchePainter(
                        fillColor: Color(0xCCF3F5F7),
                        borderColor: _greenPrimary,
                        innerAccentColor: _greenBorderLight,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                surahName,
                                overflow: TextOverflow.ellipsis,
                                textHeightBehavior: const TextHeightBehavior(
                                  applyHeightToFirstAscent: false,
                                  applyHeightToLastDescent: false,
                                ),
                                style: const TextStyle(
                                  fontFamily: 'NotoNaskhArabic',
                                  fontFamilyFallback: AppTheme.uiFontFallback,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w400,
                                  color: _greenDeep,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Transform.rotate(
                                angle: math.pi / 4,
                                child: Container(
                                  width: 5.5,
                                  height: 5.5,
                                  color: _greenSoft,
                                ),
                              ),
                            ),
                            Text(
                              'آية ${toArabicDigits(ayahNumber)}',
                              textHeightBehavior: const TextHeightBehavior(
                                applyHeightToFirstAscent: false,
                                applyHeightToLastDescent: false,
                              ),
                              style: const TextStyle(
                                fontFamily: 'NotoNaskhArabic',
                                fontFamilyFallback: AppTheme.uiFontFallback,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w400,
                                color: _greenPrimary,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 5. توقيع هادئ وبسيط في الأسفل
                  const Text(
                    'مصحف مؤمن',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'NotoNaskhArabic',
                      fontFamilyFallback: AppTheme.uiFontFallback,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF5D7670),
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شعار زخرفي إسلامي علوي (نجمة ثمانية محاطة بقوسين رقيقين)
class _TopArabesqueCrest extends StatelessWidget {
  const _TopArabesqueCrest({
    required this.primaryColor,
    required this.accentColor,
  });

  final Color primaryColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(150, 22),
      painter: _TopCrestPainter(
        primaryColor: primaryColor,
        accentColor: accentColor,
      ),
    );
  }
}

class _TopCrestPainter extends CustomPainter {
  const _TopCrestPainter({
    required this.primaryColor,
    required this.accentColor,
  });

  final Color primaryColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    final linePaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round;

    // أجنحة زخرفية مقوّسة يميناً ويساراً
    for (final dir in const [-1.0, 1.0]) {
      final path = Path()
        ..moveTo(cx + dir * 16, cy)
        ..quadraticBezierTo(cx + dir * 32, cy - 6, cx + dir * 50, cy)
        ..quadraticBezierTo(cx + dir * 60, cy + 3, cx + dir * 68, cy - 1);
      canvas.drawPath(path, linePaint);

      canvas.drawCircle(
        Offset(cx + dir * 24, cy),
        1.7,
        Paint()..color = accentColor.withValues(alpha: 0.8),
      );
    }

    // نجمة ثمانية وسطية دقيقة
    final starPath = _buildStarPolygon(Offset(cx, cy), 8, 9.5, 4.6);
    canvas.drawPath(
      starPath,
      Paint()
        ..color = primaryColor.withValues(alpha: 0.14)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      starPath,
      Paint()
        ..color = primaryColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawCircle(Offset(cx, cy), 2.1, Paint()..color = primaryColor);
  }

  @override
  bool shouldRepaint(covariant _TopCrestPainter oldDelegate) =>
      primaryColor != oldDelegate.primaryColor ||
      accentColor != oldDelegate.accentColor;
}

/// فاصل زخرفي انسيابي بين نص الآية وخرطوشة اسم السورة
class _ArabesqueFlourishDivider extends StatelessWidget {
  const _ArabesqueFlourishDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(double.infinity, 14),
      painter: _FlourishDividerPainter(color: color),
    );
  }
}

class _FlourishDividerPainter extends CustomPainter {
  const _FlourishDividerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final halfSpan = math.min(size.width * 0.40, 120.0);

    final leftGrad = Paint()
      ..shader = LinearGradient(
        colors: [Colors.transparent, color.withValues(alpha: 0.6)],
      ).createShader(Rect.fromLTRB(cx - halfSpan, 0, cx - 16, size.height))
      ..strokeWidth = 1.1;

    final rightGrad = Paint()
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0.6), Colors.transparent],
      ).createShader(Rect.fromLTRB(cx + 16, 0, cx + halfSpan, size.height))
      ..strokeWidth = 1.1;

    canvas.drawLine(Offset(cx - halfSpan, cy), Offset(cx - 16, cy), leftGrad);
    canvas.drawLine(Offset(cx + 16, cy), Offset(cx + halfSpan, cy), rightGrad);

    // زخرفة معين مزدوج في المنتصف
    final centerDiamond = Path()
      ..moveTo(cx, cy - 5.5)
      ..lineTo(cx + 9.5, cy)
      ..lineTo(cx, cy + 5.5)
      ..lineTo(cx - 9.5, cy)
      ..close();
    canvas.drawPath(
      centerDiamond,
      Paint()
        ..color = color.withValues(alpha: 0.16)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      centerDiamond,
      Paint()
        ..color = color.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawCircle(Offset(cx, cy), 2.0, Paint()..color = color);
    canvas.drawCircle(
      Offset(cx - 16, cy),
      1.6,
      Paint()..color = color.withValues(alpha: 0.65),
    );
    canvas.drawCircle(
      Offset(cx + 16, cy),
      1.6,
      Paint()..color = color.withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant _FlourishDividerPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// خرطوشة إسلامية مدببة الأطراف (مستوحاة من ترويسات المصاحف المخطوطة)
class _PointedCartouchePainter extends CustomPainter {
  const _PointedCartouchePainter({
    required this.fillColor,
    required this.borderColor,
    required this.innerAccentColor,
  });

  final Color fillColor;
  final Color borderColor;
  final Color innerAccentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _cartouchePath(Offset.zero & size, 13.0);
    final innerPath = _cartouchePath((Offset.zero & size).deflate(2.8), 10.5);

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x16084739)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35,
    );
    canvas.drawPath(
      innerPath,
      Paint()
        ..color = innerAccentColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );

    // نقطتان زخرفيتان عند الرأسين المدببين
    final dotPaint = Paint()..color = borderColor;
    canvas.drawCircle(Offset(6.5, size.height / 2), 1.8, dotPaint);
    canvas.drawCircle(
      Offset(size.width - 6.5, size.height / 2),
      1.8,
      dotPaint,
    );
  }

  static Path _cartouchePath(Rect r, double tip) {
    final midY = r.center.dy;
    final t = math.min(tip, r.width * 0.22);
    return Path()
      ..moveTo(r.left, midY)
      ..quadraticBezierTo(r.left + t * 0.45, r.top, r.left + t, r.top)
      ..lineTo(r.right - t, r.top)
      ..quadraticBezierTo(r.right - t * 0.45, r.top, r.right, midY)
      ..quadraticBezierTo(r.right - t * 0.45, r.bottom, r.right - t, r.bottom)
      ..lineTo(r.left + t, r.bottom)
      ..quadraticBezierTo(r.left + t * 0.45, r.bottom, r.left, midY)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _PointedCartouchePainter oldDelegate) =>
      fillColor != oldDelegate.fillColor ||
      borderColor != oldDelegate.borderColor ||
      innerAccentColor != oldDelegate.innerAccentColor;
}

/// رسام الخلفية الرصاصية الفاخرة مع نقوش الجيريه والنجوم الثمانية الإسلامية وتدرج مركزي ناعم
class _IslamicArabesqueBackgroundPainter extends CustomPainter {
  const _IslamicArabesqueBackgroundPainter({
    required this.centerColor,
    required this.midColor,
    required this.edgeColor,
    required this.primaryPatternColor,
    required this.secondaryPatternColor,
  });

  final Color centerColor;
  final Color midColor;
  final Color edgeColor;
  final Color primaryPatternColor;
  final Color secondaryPatternColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. خلفية رصاصية متدرجة بنعومة (فاتحة بالوسط ورمادية حجرية عند الأطراف)
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.92,
          colors: [centerColor, midColor, edgeColor],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );

    // 2. شبكة نقوش إسلامية مترابطة (نجوم ثمانية + مثمنات + بتلات هندسية)
    final starPaint = Paint()
      ..color = primaryPatternColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95;

    final webPaint = Paint()
      ..color = secondaryPatternColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    final dotPaint = Paint()
      ..color = primaryPatternColor
      ..style = PaintingStyle.fill;

    const double tile = 54.0;
    for (double y = -tile / 2; y <= size.height + tile; y += tile) {
      final rowIdx = (y / tile).round();
      final xShift = rowIdx.isOdd ? tile / 2 : 0.0;
      for (double x = -tile / 2 + xShift; x <= size.width + tile; x += tile) {
        final c = Offset(x, y);

        // مثمن خارجي رابط بين النجوم
        final octagon = _buildRegularPolygon(c, 8, tile * 0.44, math.pi / 8);
        canvas.drawPath(octagon, webPaint);

        // نجمة ثمانية إسلامية حادة
        final star = _buildStarPolygon(c, 8, tile * 0.28, tile * 0.14);
        canvas.drawPath(star, starPaint);

        // قلب هندسي صغير
        canvas.drawCircle(c, 3.2, webPaint);
        canvas.drawCircle(c, 1.5, dotPaint);
      }
    }

    // 3. هالة وسطية رصاصية ناعمة تُبرز الكتابة الخضراء بوضوح فائق مع بقاء النقوش واضحة حولها
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.66,
          colors: [
            centerColor.withValues(alpha: 0.72),
            centerColor.withValues(alpha: 0.34),
            centerColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _IslamicArabesqueBackgroundPainter oldDelegate) {
    return centerColor != oldDelegate.centerColor ||
        midColor != oldDelegate.midColor ||
        edgeColor != oldDelegate.edgeColor ||
        primaryPatternColor != oldDelegate.primaryPatternColor ||
        secondaryPatternColor != oldDelegate.secondaryPatternColor;
  }
}

/// رسام البرواز الإسلامي المخطوطي (إطار مزدوج بزوايا مقوّسة + شريط حبيبي + نجوم ركنية + تاج قوسي)
class _IslamicManuscriptFramePainter extends CustomPainter {
  const _IslamicManuscriptFramePainter({
    required this.outerColor,
    required this.innerColor,
    required this.accentColor,
    required this.paperColor,
  });

  final Color outerColor;
  final Color innerColor;
  final Color accentColor;
  final Color paperColor;

  @override
  void paint(Canvas canvas, Size size) {
    final outerRect = Rect.fromLTWH(11, 11, size.width - 22, size.height - 22);
    final midRect = outerRect.deflate(4.2);
    final innerRect = outerRect.deflate(8.2);

    // 1. الإطار الخارجي الرئيسي بزوايا إسلامية مقوّسة للداخل
    canvas.drawPath(
      _scallopedCornerFrame(outerRect, 18.0),
      Paint()
        ..color = outerColor.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 2. الإطار الأوسط الدقيق + حبات زخرفية موزعة بانتظام على الأضلاع
    canvas.drawPath(
      _scallopedCornerFrame(midRect, 15.0),
      Paint()
        ..color = innerColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );

    // 3. الإطار الداخلي مع لمسة ضوء بيضاء لإبراز العمق
    canvas.drawPath(
      _scallopedCornerFrame(innerRect, 12.0),
      Paint()
        ..color = outerColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
    canvas.drawPath(
      _scallopedCornerFrame(innerRect.deflate(1.2), 11.2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // 4. نقاط زخرفية دقيقة داخل الشريط بين الإطارين على الأضلاع الأربعة
    final beadPaint = Paint()..color = outerColor.withValues(alpha: 0.55);
    const beadSpacing = 14.0;
    for (
      double x = outerRect.left + 26;
      x <= outerRect.right - 26;
      x += beadSpacing
    ) {
      if ((x - size.width / 2).abs() < 28) continue;
      canvas.drawCircle(Offset(x, midRect.top), 1.1, beadPaint);
      canvas.drawCircle(Offset(x, midRect.bottom), 1.1, beadPaint);
    }
    for (
      double y = outerRect.top + 26;
      y <= outerRect.bottom - 26;
      y += beadSpacing
    ) {
      if ((y - size.height / 2).abs() < 18) continue;
      canvas.drawCircle(Offset(midRect.left, y), 1.1, beadPaint);
      canvas.drawCircle(Offset(midRect.right, y), 1.1, beadPaint);
    }

    // 5. نجوم الزوايا الأربع المزخرفة (شمسات ركنية)
    final corners = [
      Offset(outerRect.left + 12.5, outerRect.top + 12.5),
      Offset(outerRect.right - 12.5, outerRect.top + 12.5),
      Offset(outerRect.left + 12.5, outerRect.bottom - 12.5),
      Offset(outerRect.right - 12.5, outerRect.bottom - 12.5),
    ];
    for (final c in corners) {
      final star = _buildStarPolygon(c, 8, 9.2, 4.4);
      canvas.drawPath(star, Paint()..color = paperColor);
      canvas.drawPath(
        star,
        Paint()
          ..color = outerColor.withValues(alpha: 0.16)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        star,
        Paint()
          ..color = outerColor.withValues(alpha: 0.90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15,
      );
      canvas.drawCircle(c, 2.0, Paint()..color = accentColor);
    }

    // 6. تاج قوسي إسلامي متماثل في منتصف الحافتين العلوية والسفلية
    _drawArchFinial(
      canvas,
      Offset(size.width / 2, outerRect.top + 4.0),
      pointingUp: true,
    );
    _drawArchFinial(
      canvas,
      Offset(size.width / 2, outerRect.bottom - 4.0),
      pointingUp: false,
    );

    // 7. حلية جانبية دقيقة في منتصف الحافتين اليمنى واليسرى
    _drawSideJewel(canvas, Offset(midRect.left, size.height / 2));
    _drawSideJewel(canvas, Offset(midRect.right, size.height / 2));
  }

  static Path _scallopedCornerFrame(Rect r, double cut) {
    return Path()
      ..moveTo(r.left + cut, r.top)
      ..lineTo(r.right - cut, r.top)
      ..quadraticBezierTo(r.right - cut, r.top + cut, r.right, r.top + cut)
      ..lineTo(r.right, r.bottom - cut)
      ..quadraticBezierTo(
        r.right - cut,
        r.bottom - cut,
        r.right - cut,
        r.bottom,
      )
      ..lineTo(r.left + cut, r.bottom)
      ..quadraticBezierTo(r.left + cut, r.bottom - cut, r.left, r.bottom - cut)
      ..lineTo(r.left, r.top + cut)
      ..quadraticBezierTo(r.left + cut, r.top + cut, r.left + cut, r.top)
      ..close();
  }

  void _drawArchFinial(
    Canvas canvas,
    Offset center, {
    required bool pointingUp,
  }) {
    final dir = pointingUp ? -1.0 : 1.0;
    final arch = Path()
      ..moveTo(center.dx - 24, center.dy)
      ..quadraticBezierTo(
        center.dx - 11,
        center.dy + dir * 2,
        center.dx,
        center.dy + dir * 9.5,
      )
      ..quadraticBezierTo(
        center.dx + 11,
        center.dy + dir * 2,
        center.dx + 24,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + 11,
        center.dy - dir * 2,
        center.dx,
        center.dy - dir * 7.5,
      )
      ..quadraticBezierTo(
        center.dx - 11,
        center.dy - dir * 2,
        center.dx - 24,
        center.dy,
      )
      ..close();

    canvas.drawPath(arch, Paint()..color = paperColor);
    canvas.drawPath(
      arch,
      Paint()
        ..color = outerColor.withValues(alpha: 0.14)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      arch,
      Paint()
        ..color = outerColor.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35,
    );
    canvas.drawCircle(
      Offset(center.dx, center.dy + dir * 0.8),
      2.4,
      Paint()..color = accentColor,
    );
  }

  void _drawSideJewel(Canvas canvas, Offset center) {
    final jewel = Path()
      ..moveTo(center.dx, center.dy - 11)
      ..lineTo(center.dx + 4.8, center.dy)
      ..lineTo(center.dx, center.dy + 11)
      ..lineTo(center.dx - 4.8, center.dy)
      ..close();
    canvas.drawPath(jewel, Paint()..color = paperColor);
    canvas.drawPath(
      jewel,
      Paint()
        ..color = outerColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
    canvas.drawCircle(center, 1.8, Paint()..color = accentColor);
  }

  @override
  bool shouldRepaint(covariant _IslamicManuscriptFramePainter oldDelegate) {
    return outerColor != oldDelegate.outerColor ||
        innerColor != oldDelegate.innerColor ||
        accentColor != oldDelegate.accentColor ||
        paperColor != oldDelegate.paperColor;
  }
}

/// بناء مسار نجمة هندسية إسلامية دقيقة (مثل النجمة الثمانية)
Path _buildStarPolygon(
  Offset center,
  int points,
  double outerRadius,
  double innerRadius,
) {
  final path = Path();
  final totalVertices = points * 2;
  final step = math.pi / points;
  for (int i = 0; i < totalVertices; i++) {
    final angle = -math.pi / 2 + i * step;
    final r = i.isEven ? outerRadius : innerRadius;
    final x = center.dx + r * math.cos(angle);
    final y = center.dy + r * math.sin(angle);
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

/// بناء مضلع منتظم (مثل المثمنات المترابطة في نقوش الجيريه)
Path _buildRegularPolygon(
  Offset center,
  int sides,
  double radius,
  double startAngle,
) {
  final path = Path();
  final step = (math.pi * 2) / sides;
  for (int i = 0; i < sides; i++) {
    final angle = startAngle + i * step;
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

/// نافذة معاينة ومشاركة الآية (مشاركة كصورة مزخرفة أو مشاركة كنص)
Future<void> showAyahShareSheet({
  required BuildContext context,
  required int surahNumber,
  required String surahName,
  required int ayahNumber,
  required String ayahText,
  required int pageNumber,
  Offset? anchorPosition,
  ValueChanged<ShareOutcome>? onShareCompleted,
}) {
  final layout = ResponsiveScope.of(context);
  final responsiveController = ResponsiveScope.controllerOf(context);
  final fontController = FontScaleScope.of(context);

  final content = _AyahShareSheetBody(
    surahNumber: surahNumber,
    surahName: surahName,
    ayahNumber: ayahNumber,
    ayahText: ayahText,
    pageNumber: pageNumber,
    quranFont: fontController.quranFont,
    anchorPosition: anchorPosition,
    onShareCompleted: onShareCompleted,
  );

  if (layout.screenSize.width >= 680) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final media = MediaQuery.sizeOf(dialogContext);
        return Dialog(
          key: const ValueKey('ayah_share_sheet'),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ResponsiveScope(
            info: layout,
            controller: responsiveController,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.min(540, media.width * 0.92),
                maxHeight: media.height * 0.90,
              ),
              child: content,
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
      return FractionallySizedBox(
        heightFactor: 0.88,
        child: ResponsiveScope(
          info: layout,
          controller: responsiveController,
          child: KeyedSubtree(
            key: const ValueKey('ayah_share_sheet'),
            child: content,
          ),
        ),
      );
    },
  );
}

class _AyahShareSheetBody extends StatefulWidget {
  const _AyahShareSheetBody({
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.ayahText,
    required this.pageNumber,
    required this.quranFont,
    this.anchorPosition,
    this.onShareCompleted,
  });

  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String ayahText;
  final int pageNumber;
  final QuranFontFamily quranFont;
  final Offset? anchorPosition;
  final ValueChanged<ShareOutcome>? onShareCompleted;

  @override
  State<_AyahShareSheetBody> createState() => _AyahShareSheetBodyState();
}

class _AyahShareSheetBodyState extends State<_AyahShareSheetBody> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _isExportingImage = false;

  String get _formattedText =>
      '﴿${widget.ayahText}﴾\n[${widget.surahName}: ${toArabicDigits(widget.ayahNumber)}]';

  String get _subject =>
      '${widget.surahName} - آية ${toArabicDigits(widget.ayahNumber)}';

  Future<void> _shareAsImage() async {
    if (_isExportingImage) return;
    final boundary =
        _cardBoundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return;

    final ui.Image image = boundary.toImageSync(pixelRatio: 3.0);
    setState(() => _isExportingImage = true);

    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = byteData?.buffer.asUint8List();
      if (bytes == null || bytes.isEmpty) {
        if (mounted) setState(() => _isExportingImage = false);
        return;
      }

      final fileName = 'ayah_${widget.surahNumber}_${widget.ayahNumber}.png';
      final outcome = await ShareService.shareImage(
        bytes,
        fileName: fileName,
        subject: _subject,
        fallbackText: _formattedText,
        anchorPosition: widget.anchorPosition,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onShareCompleted?.call(outcome);
    } finally {
      if (mounted) {
        setState(() => _isExportingImage = false);
      }
    }
  }

  Future<void> _shareAsText() async {
    final outcome = await ShareService.shareText(
      _formattedText,
      subject: _subject,
      anchorPosition: widget.anchorPosition,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onShareCompleted?.call(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customColors = context.colors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. العنوان العلوي
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: customColors.navActive.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.share_rounded,
                  size: 19,
                  color: customColors.navActive,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مشاركة الآية',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${widget.surahName} • آية ${toArabicDigits(widget.ayahNumber)}',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: customColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('ayah_share_close_btn'),
                tooltip: 'إغلاق',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 2. معاينة حية لبطاقة الآية المصورة
          Flexible(
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: RepaintBoundary(
                    key: _cardBoundaryKey,
                    child: AyahShareCard(
                      key: const ValueKey('ayah_share_card_preview'),
                      surahNumber: widget.surahNumber,
                      surahName: widget.surahName,
                      ayahNumber: widget.ayahNumber,
                      ayahText: widget.ayahText,
                      pageNumber: widget.pageNumber,
                      quranFont: widget.quranFont,
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 3. أزرار المشاركة: مشاركة كصورة + مشاركة كنص
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  key: const ValueKey('share_as_image_btn'),
                  onPressed: _isExportingImage ? null : _shareAsImage,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _isExportingImage
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.image_rounded, size: 19),
                  label: Text(
                    _isExportingImage ? 'جاري تجهيز الصورة...' : 'مشاركة كصورة',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  key: const ValueKey('share_as_text_btn'),
                  onPressed: _isExportingImage ? null : _shareAsText,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.text_snippet_outlined, size: 18),
                  label: const Text(
                    'مشاركة نص',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
