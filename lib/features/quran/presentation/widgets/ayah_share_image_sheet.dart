import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/quran_font_family.dart';
import '../../../../core/utils/share_service.dart';
import '../../audio/audio_offline_manager.dart';
import '../../audio/quran_audio_controller.dart';
import '../../data/sample_mushaf_pages.dart';
import 'quran_audio_sheets.dart';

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

/// بطاقة الآية القرآنية السينمائية المصممة خصيصاً للفيديو:
/// - خلفية زمردية ليلية عميقة متدرجة مع إضاءة محراب دافئة ونقوش إسلامية ذهبية
/// - برواز محراب إسلامي مقوّس ذهبي مزدوج بزوايا منقوشة وقنديل نجمي علوي
/// - كتابة عاجية لؤلؤية فائقة التباين بالخط القرآني + رقم الآية بالذهبي
/// - خرطوشة ذهبية لاسم السورة ورقم الآية + شارة القارئ مع موجات صوتية زخرفية
class AyahVideoCard extends StatelessWidget {
  const AyahVideoCard({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.ayahText,
    required this.reciterName,
    required this.quranFont,
    this.progressSlotKey,
    this.previewProgress = 0.38,
  });

  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String ayahText;
  final String reciterName;
  final QuranFontFamily quranFont;
  final GlobalKey? progressSlotKey;
  final double previewProgress;

  /// لون خلفية الإطار السينمائي للفيديو (يُمرّر للمُشفّر الأصلي لتوحيد الهوامش بلا حواف)
  static const int videoBgColorValue = 0xFF05221B;

  static const Color _emeraldCenter = Color(0xFF0E4A3B);
  static const Color _emeraldMid = Color(0xFF072D24);
  static const Color _emeraldEdge = Color(0xFF041A14);
  static const Color _goldBright = Color(0xFFD8B568);
  static const Color _goldSoft = Color(0xFF9C7F44);
  static const Color _goldPale = Color(0xFFEBD398);
  static const Color _ivoryText = Color(0xFFFAF6EE);
  static const Color _patternGold = Color(0x1FD8B568);
  static const Color _patternTeal = Color(0x1680B8A8);

  double _computeAyahFontSize() {
    final len = ayahText.length;
    if (len <= 55) return 26.5;
    if (len <= 115) return 23.0;
    if (len <= 210) return 20.0;
    if (len <= 360) return 17.5;
    if (len <= 600) return 15.2;
    return 13.6;
  }

  @override
  Widget build(BuildContext context) {
    final displayText = quranFont == QuranFontFamily.uthmanicWarsh
        ? ayahText.replaceAll('\u0671', '\u0627')
        : ayahText;
    final baseFontSize = _computeAyahFontSize();
    final effectiveFontSize = (baseFontSize * quranFont.sizeMultiplier).clamp(
      13.0,
      29.5,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 410),
          child: CustomPaint(
            painter: const _IslamicVideoBackdropPainter(
              centerColor: _emeraldCenter,
              midColor: _emeraldMid,
              edgeColor: _emeraldEdge,
              goldPatternColor: _patternGold,
              tealPatternColor: _patternTeal,
              archGlowColor: _goldBright,
            ),
            foregroundPainter: const _IslamicMihrabVideoFramePainter(
              goldColor: _goldBright,
              softGoldColor: _goldSoft,
              paleGoldColor: _goldPale,
              backdropColor: _emeraldEdge,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(34, 62, 34, 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. نص الآية بالكتابة العاجية المضيئة + رقم الآية بالذهبي
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontFamily: quranFont.fontFamily,
                          fontFamilyFallback: AppTheme.quranFontFallback,
                          fontSize: effectiveFontSize,
                          height: math.max(quranFont.lineHeight, 1.94),
                          color: _ivoryText,
                          fontWeight: FontWeight.w400,
                          shadows: const [
                            Shadow(
                              color: Color(0xAA02100C),
                              offset: Offset(0, 1.5),
                              blurRadius: 4.0,
                            ),
                          ],
                        ),
                        children: [
                          TextSpan(text: '$displayText '),
                          TextSpan(
                            text: '﴿${toArabicDigits(ayahNumber)}﴾',
                            style: TextStyle(
                              color: _goldPale,
                              fontSize: effectiveFontSize * 0.88,
                              fontWeight: FontWeight.w400,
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

                  const SizedBox(height: 22),

                  // 2. فاصل زخرفي ذهبي انسيابي
                  const _ArabesqueFlourishDivider(color: _goldBright),

                  const SizedBox(height: 15),

                  // 3. خرطوشة ذهبية لاسم السورة ورقم الآية فقط (بدون رقم صفحة أو جزء)
                  Center(
                    child: CustomPaint(
                      painter: const _PointedCartouchePainter(
                        fillColor: Color(0xCC062820),
                        borderColor: _goldBright,
                        innerAccentColor: _goldSoft,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 8,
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
                                  fontSize: 16.0,
                                  fontWeight: FontWeight.w400,
                                  color: _ivoryText,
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
                                  color: _goldBright,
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
                                fontSize: 15.0,
                                fontWeight: FontWeight.w400,
                                color: _goldPale,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 13),

                  // 4. شارة القارئ مع زخرفة موجات صوتية ذهبية دقيقة
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x66031914),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _goldBright.withValues(alpha: 0.34),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const _AudioWaveOrnament(color: _goldBright),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'بصوت: $reciterName',
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: const TextHeightBehavior(
                                applyHeightToFirstAscent: false,
                                applyHeightToLastDescent: false,
                              ),
                              style: const TextStyle(
                                fontFamily: 'NotoNaskhArabic',
                                fontFamilyFallback: AppTheme.uiFontFallback,
                                fontSize: 12.8,
                                fontWeight: FontWeight.w400,
                                color: _goldPale,
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const _AudioWaveOrnament(
                            color: _goldBright,
                            mirrored: true,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 5. شريط التقدّم الإسلامي الذهبي (يتحرّك بسلاسة مع التلاوة داخل الفيديو المُصدّر والمعاينة)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: KeyedSubtree(
                      key: progressSlotKey,
                      child: IslamicVideoProgressBar(
                        key: const ValueKey('ayah_video_islamic_progress'),
                        progress: previewProgress,
                        height: 26,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // 6. توقيع هادئ
                  const Text(
                    'مصحف مؤمن',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'NotoNaskhArabic',
                      fontFamilyFallback: AppTheme.uiFontFallback,
                      fontSize: 11.0,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF7CA094),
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

/// شريط تقدّم إسلامي فاخر (خلفية زمردية داكنة مؤطرة بالذهبي + نهايتان معينيتان + حبيبات ذهبية
/// + تعبئة ذهبية متوهّجة + نجمة ثمانية ذهبية تنساب مع التلاوة)
class IslamicVideoProgressBar extends StatelessWidget {
  const IslamicVideoProgressBar({
    super.key,
    required this.progress,
    this.height = 26.0,
    this.showCapsuleBackground = true,
    this.onProgressChanged,
  });

  final double progress;
  final double height;
  final bool showCapsuleBackground;
  final ValueChanged<double>? onProgressChanged;

  void _handleGesture(Offset localPos, double width) {
    final callback = onProgressChanged;
    if (callback == null || width <= 0) return;
    final padX = math.max(height * 0.72, 16.0);
    final trackSpan = math.max(1.0, width - padX * 2);
    final frac = ((localPos.dx - padX) / trackSpan).clamp(0.0, 1.0);
    callback(frac);
  }

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final painted = SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _IslamicProgressBarPainter(
          progress: clamped,
          showCapsuleBackground: showCapsuleBackground,
        ),
      ),
    );

    if (onProgressChanged == null) {
      return painted;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _handleGesture(d.localPosition, w),
          onHorizontalDragStart: (d) => _handleGesture(d.localPosition, w),
          onHorizontalDragUpdate: (d) => _handleGesture(d.localPosition, w),
          child: painted,
        );
      },
    );
  }
}

class _IslamicProgressBarPainter extends CustomPainter {
  const _IslamicProgressBarPainter({
    required this.progress,
    required this.showCapsuleBackground,
  });

  final double progress;
  final bool showCapsuleBackground;

  static const Color _capsuleFill = Color(0xFF041C16);
  static const Color _goldDark = Color(0xFF8F7035);
  static const Color _goldMid = Color(0xFFD8B568);
  static const Color _goldBright = Color(0xFFFFF0C2);
  static const Color _trackBg = Color(0xFF0B352A);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = size.width;
    if (w <= 8 || h <= 4) return;
    final cy = h / 2;

    // 1. كبسولة إسلامية مدببة الأطراف بخلفية زمردية داكنة لإبراز التوهّج الذهبي
    if (showCapsuleBackground) {
      final capsuleRect = Rect.fromLTWH(0.6, 0.6, w - 1.2, h - 1.2);
      final capsulePath = _PointedCartouchePainter._cartouchePath(
        capsuleRect,
        h * 0.44,
      );
      canvas.drawPath(capsulePath, Paint()..color = _capsuleFill);
      canvas.drawPath(
        capsulePath,
        Paint()
          ..color = _goldMid.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
    }

    // 2. هندسة المسار بين الحلْيتين المعينيتين في الطرفين
    final padX = math.max(h * 0.72, 16.0);
    final trackLeft = padX;
    final trackRight = math.max(trackLeft + 4.0, w - padX);
    final trackWidth = trackRight - trackLeft;
    final trackHeight = math.max(3.4, h * 0.17);
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        trackLeft,
        cy - trackHeight / 2,
        trackRight,
        cy + trackHeight / 2,
      ),
      Radius.circular(trackHeight / 2),
    );

    // حلْيتان معينيتان ذهبيتان عند بداية ونهاية الشريط
    _drawEndDiamond(canvas, Offset(trackLeft - h * 0.30, cy), h * 0.17, filled: progress > 0.01);
    _drawEndDiamond(canvas, Offset(trackRight + h * 0.30, cy), h * 0.17, filled: progress >= 0.99);

    // 3. مسار الخلفية المحفور مع إطار ذهبي رقيق
    canvas.drawRRect(trackRect, Paint()..color = _trackBg);
    canvas.drawRRect(
      trackRect,
      Paint()
        ..color = _goldMid.withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );

    // حبيبات زخرفية ذهبية دقيقة على طول المسار غير الممتلئ
    final headX = trackLeft + trackWidth * progress;
    const beadCount = 13;
    final beadPaint = Paint()..color = _goldMid.withValues(alpha: 0.34);
    for (int i = 1; i < beadCount; i++) {
      final bx = trackLeft + trackWidth * (i / beadCount);
      if (bx > headX + 6) {
        canvas.drawCircle(Offset(bx, cy), math.max(0.9, h * 0.038), beadPaint);
      }
    }

    // 4. التعبئة الذهبية المتدرجة مع هالة ضوئية دافئة
    if (headX > trackLeft + 1.0) {
      final fillRect = Rect.fromLTRB(
        trackLeft,
        cy - trackHeight / 2,
        headX,
        cy + trackHeight / 2,
      );
      final fillRRect = RRect.fromRectAndRadius(
        fillRect,
        Radius.circular(trackHeight / 2),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          fillRect.inflate(1.6),
          Radius.circular(trackHeight),
        ),
        Paint()
          ..color = _goldMid.withValues(alpha: 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
      );
      canvas.drawRRect(
        fillRRect,
        Paint()
          ..shader = const LinearGradient(
            colors: [_goldDark, _goldMid, _goldBright],
            stops: [0.0, 0.65, 1.0],
          ).createShader(fillRect),
      );
    }

    // 5. النجمة الثمانية الإسلامية الذهبية المنسابة عند رأس التقدّم
    final starCenter = Offset(headX, cy);
    final starOuterR = h * 0.33;
    final starInnerR = h * 0.165;

    // هالة ضوئية حول النجمة
    canvas.drawCircle(
      starCenter,
      starOuterR * 1.15,
      Paint()
        ..color = _goldBright.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
    );

    final starPath = _buildStarPolygon(starCenter, 8, starOuterR, starInnerR);
    canvas.drawPath(starPath, Paint()..color = _capsuleFill);
    canvas.drawPath(
      starPath,
      Paint()
        ..color = _goldMid.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      starPath,
      Paint()
        ..color = _goldBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
    canvas.drawCircle(starCenter, h * 0.085, Paint()..color = _goldBright);
  }

  void _drawEndDiamond(
    Canvas canvas,
    Offset center,
    double radius, {
    required bool filled,
  }) {
    final p = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + radius * 1.15, center.dy)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - radius * 1.15, center.dy)
      ..close();
    canvas.drawPath(
      p,
      Paint()..color = filled ? _goldMid.withValues(alpha: 0.85) : _trackBg,
    );
    canvas.drawPath(
      p,
      Paint()
        ..color = _goldMid.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _IslamicProgressBarPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      showCapsuleBackground != oldDelegate.showCapsuleBackground;
}

/// زخرفة موجات صوتية ذهبية رقيقة بجانب اسم القارئ على بطاقة الفيديو
class _AudioWaveOrnament extends StatelessWidget {
  const _AudioWaveOrnament({required this.color, this.mirrored = false});

  final Color color;
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final heights = mirrored
        ? const [10.0, 6.0, 12.0, 5.0]
        : const [5.0, 12.0, 6.0, 10.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (int i = 0; i < heights.length; i++) ...[
          Container(
            width: 2.0,
            height: heights[i],
            decoration: BoxDecoration(
              color: color.withValues(alpha: i.isEven ? 0.85 : 0.60),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          if (i < heights.length - 1) const SizedBox(width: 2.2),
        ],
      ],
    );
  }
}

/// رسام الخلفية الزمردية الليلية للفيديو مع نقوش الجيريه الذهبية وإضاءة المحراب العلوية
class _IslamicVideoBackdropPainter extends CustomPainter {
  const _IslamicVideoBackdropPainter({
    required this.centerColor,
    required this.midColor,
    required this.edgeColor,
    required this.goldPatternColor,
    required this.tealPatternColor,
    required this.archGlowColor,
  });

  final Color centerColor;
  final Color midColor;
  final Color edgeColor;
  final Color goldPatternColor;
  final Color tealPatternColor;
  final Color archGlowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. تدرج زمردي عميق فاخر
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.18),
          radius: 0.98,
          colors: [centerColor, midColor, edgeColor],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // 2. هالة ضوئية ذهبية ناعمة تنبثق من قمة المحراب
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.82),
          radius: 0.72,
          colors: [
            archGlowColor.withValues(alpha: 0.22),
            archGlowColor.withValues(alpha: 0.06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect),
    );

    // 3. شبكة نقوش إسلامية ذهبية (مثمنات + نجوم ثمانية مترابطة)
    final goldStroke = Paint()
      ..color = goldPatternColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    final tealStroke = Paint()
      ..color = tealPatternColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;

    final dotPaint = Paint()
      ..color = goldPatternColor
      ..style = PaintingStyle.fill;

    const double tile = 56.0;
    for (double y = -tile / 2; y <= size.height + tile; y += tile) {
      final rowIdx = (y / tile).round();
      final xShift = rowIdx.isOdd ? tile / 2 : 0.0;
      for (double x = -tile / 2 + xShift; x <= size.width + tile; x += tile) {
        final c = Offset(x, y);
        canvas.drawPath(
          _buildRegularPolygon(c, 8, tile * 0.44, math.pi / 8),
          tealStroke,
        );
        canvas.drawPath(
          _buildStarPolygon(c, 8, tile * 0.27, tile * 0.135),
          goldStroke,
        );
        canvas.drawCircle(c, 1.4, dotPaint);
      }
    }

    // 4. ظل ناعم حول المركز لإبراز النص العاجي بوضوح سينمائي
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.05),
          radius: 0.65,
          colors: [
            midColor.withValues(alpha: 0.56),
            midColor.withValues(alpha: 0.22),
            Colors.transparent,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _IslamicVideoBackdropPainter oldDelegate) {
    return centerColor != oldDelegate.centerColor ||
        midColor != oldDelegate.midColor ||
        edgeColor != oldDelegate.edgeColor ||
        goldPatternColor != oldDelegate.goldPatternColor ||
        tealPatternColor != oldDelegate.tealPatternColor ||
        archGlowColor != oldDelegate.archGlowColor;
  }
}

/// رسام برواز المحراب الإسلامي الذهبي المخصص لبطاقة الفيديو
class _IslamicMihrabVideoFramePainter extends CustomPainter {
  const _IslamicMihrabVideoFramePainter({
    required this.goldColor,
    required this.softGoldColor,
    required this.paleGoldColor,
    required this.backdropColor,
  });

  final Color goldColor;
  final Color softGoldColor;
  final Color paleGoldColor;
  final Color backdropColor;

  @override
  void paint(Canvas canvas, Size size) {
    final outerRect = Rect.fromLTWH(11, 11, size.width - 22, size.height - 22);
    final innerRect = outerRect.deflate(5.5);

    // 1. إطار خارجي ذهبي مقوّس الزوايا
    canvas.drawPath(
      _IslamicManuscriptFramePainter._scallopedCornerFrame(outerRect, 16.0),
      Paint()
        ..color = goldColor.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75,
    );

    canvas.drawPath(
      _IslamicManuscriptFramePainter._scallopedCornerFrame(innerRect, 12.0),
      Paint()
        ..color = softGoldColor.withValues(alpha: 0.58)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );

    // 2. قوس المحراب الإسلامي المدبّب المزدوج في الجزء العلوي من البطاقة
    final archRect = Rect.fromLTWH(
      innerRect.left + 5,
      innerRect.top + 4,
      innerRect.width - 10,
      innerRect.height - 8,
    );
    final outerArch = _buildMihrabArchPath(archRect, shoulderDrop: 46.0);
    final innerArch = _buildMihrabArchPath(
      archRect.deflate(3.8),
      shoulderDrop: 43.0,
    );

    canvas.drawPath(
      outerArch,
      Paint()
        ..color = goldColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35,
    );
    canvas.drawPath(
      innerArch,
      Paint()
        ..color = paleGoldColor.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );

    // 3. زخرفة قنديل نجمي يتدلّى من قمة المحراب
    final apexX = size.width / 2;
    final apexY = archRect.top;
    canvas.drawLine(
      Offset(apexX, apexY + 2),
      Offset(apexX, apexY + 18),
      Paint()
        ..color = goldColor.withValues(alpha: 0.85)
        ..strokeWidth = 1.1,
    );
    final pendantCenter = Offset(apexX, apexY + 25);
    final pendantStar = _buildStarPolygon(pendantCenter, 8, 8.8, 4.3);
    canvas.drawPath(pendantStar, Paint()..color = backdropColor);
    canvas.drawPath(
      pendantStar,
      Paint()
        ..color = goldColor.withValues(alpha: 0.24)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      pendantStar,
      Paint()
        ..color = paleGoldColor.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
    canvas.drawCircle(pendantCenter, 2.2, Paint()..color = paleGoldColor);

    // 4. نجوم ذهبية ركنية في الزوايا الأربع
    final corners = [
      Offset(outerRect.left + 12.0, outerRect.top + 12.0),
      Offset(outerRect.right - 12.0, outerRect.top + 12.0),
      Offset(outerRect.left + 12.0, outerRect.bottom - 12.0),
      Offset(outerRect.right - 12.0, outerRect.bottom - 12.0),
    ];
    for (final c in corners) {
      final star = _buildStarPolygon(c, 8, 8.2, 3.8);
      canvas.drawPath(star, Paint()..color = backdropColor);
      canvas.drawPath(
        star,
        Paint()
          ..color = goldColor.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        star,
        Paint()
          ..color = goldColor.withValues(alpha: 0.90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      canvas.drawCircle(c, 1.8, Paint()..color = paleGoldColor);
    }

    // 5. حلية قوسية ذهبية في منتصف الحافة السفلية
    final bottomCenter = Offset(apexX, outerRect.bottom - 2.5);
    final finial = Path()
      ..moveTo(bottomCenter.dx - 22, bottomCenter.dy)
      ..quadraticBezierTo(
        bottomCenter.dx - 10,
        bottomCenter.dy + 2,
        bottomCenter.dx,
        bottomCenter.dy + 7.5,
      )
      ..quadraticBezierTo(
        bottomCenter.dx + 10,
        bottomCenter.dy + 2,
        bottomCenter.dx + 22,
        bottomCenter.dy,
      )
      ..quadraticBezierTo(
        bottomCenter.dx + 10,
        bottomCenter.dy - 2,
        bottomCenter.dx,
        bottomCenter.dy - 6.5,
      )
      ..quadraticBezierTo(
        bottomCenter.dx - 10,
        bottomCenter.dy - 2,
        bottomCenter.dx - 22,
        bottomCenter.dy,
      )
      ..close();
    canvas.drawPath(finial, Paint()..color = backdropColor);
    canvas.drawPath(
      finial,
      Paint()
        ..color = goldColor.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      finial,
      Paint()
        ..color = goldColor.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(bottomCenter, 2.1, Paint()..color = paleGoldColor);
  }

  static Path _buildMihrabArchPath(Rect r, {required double shoulderDrop}) {
    final cx = r.center.dx;
    final shoulderY = r.top + shoulderDrop;
    final w = r.width;
    return Path()
      ..moveTo(cx, r.top)
      // النصف الأيمن من قوس المحراب (انحناء أوجي إسلامي ناعم)
      ..cubicTo(
        cx + w * 0.14,
        r.top + shoulderDrop * 0.14,
        r.right - w * 0.04,
        r.top + shoulderDrop * 0.45,
        r.right,
        shoulderY,
      )
      ..lineTo(r.right, r.bottom - 14)
      ..quadraticBezierTo(r.right, r.bottom, r.right - 14, r.bottom)
      ..lineTo(r.left + 14, r.bottom)
      ..quadraticBezierTo(r.left, r.bottom, r.left, r.bottom - 14)
      ..lineTo(r.left, shoulderY)
      // النصف الأيسر المتماثل من قوس المحراب
      ..cubicTo(
        r.left + w * 0.04,
        r.top + shoulderDrop * 0.45,
        cx - w * 0.14,
        r.top + shoulderDrop * 0.14,
        cx,
        r.top,
      )
      ..close();
  }

  @override
  bool shouldRepaint(covariant _IslamicMihrabVideoFramePainter oldDelegate) {
    return goldColor != oldDelegate.goldColor ||
        softGoldColor != oldDelegate.softGoldColor ||
        paleGoldColor != oldDelegate.paleGoldColor ||
        backdropColor != oldDelegate.backdropColor;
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

enum _ShareMode { image, video }

class _AyahShareSheetBodyState extends State<_AyahShareSheetBody> {
  final GlobalKey _imageCardBoundaryKey = GlobalKey();
  final GlobalKey _videoCardBoundaryKey = GlobalKey();
  final GlobalKey _videoProgressSlotKey = GlobalKey();

  _ShareMode _mode = _ShareMode.image;
  bool _isExportingImage = false;
  bool _isPreparingVideo = false;
  bool _isSharingReadyVideo = false;
  String? _videoStatusLabel;
  String? _errorText;

  // حالة الفيديو المُجهّز للمعاينة قبل المشاركة (عرض ثم مشاركة)
  ComposedVideoResult? _readyVideo;
  Uint8List? _readyVideoFrameBytes;
  List<double>? _readyProgressRect;
  String? _readyReciterName;
  String? _readyReciterShortName;

  // مشغل صوت المعاينة المخصص للفيديو الجاهز
  AudioPlayer? _previewPlayer;
  final List<StreamSubscription<dynamic>> _previewSubs =
      <StreamSubscription<dynamic>>[];
  bool _previewPlaying = false;
  Duration _previewPosition = Duration.zero;
  Duration _previewDuration = Duration.zero;

  bool get _isBusy =>
      _isExportingImage || _isPreparingVideo || _isSharingReadyVideo;

  String get _formattedText =>
      '﴿${widget.ayahText}﴾\n[${widget.surahName}: ${toArabicDigits(widget.ayahNumber)}]';

  String get _subject =>
      '${widget.surahName} - آية ${toArabicDigits(widget.ayahNumber)}';

  @override
  void dispose() {
    _disposePreviewPlayer();
    super.dispose();
  }

  void _disposePreviewPlayer() {
    for (final sub in _previewSubs) {
      unawaited(sub.cancel());
    }
    _previewSubs.clear();
    final player = _previewPlayer;
    _previewPlayer = null;
    if (player != null) {
      unawaited(player.dispose().catchError((_) {}));
    }
  }

  Future<void> _pausePreviewAudio() async {
    final player = _previewPlayer;
    if (player == null) return;
    try {
      await player.pause();
    } catch (_) {}
  }

  Future<void> _initAndPlayPreviewAudio({
    required String videoPath,
    required String reciterId,
  }) async {
    _disposePreviewPlayer();
    if (!mounted) return;
    setState(() {
      _previewPlaying = false;
      _previewPosition = Duration.zero;
      _previewDuration = Duration.zero;
    });

    try {
      final player = AudioPlayer();
      _previewPlayer = player;

      _previewSubs.add(
        player.playerStateStream.listen((state) {
          if (!mounted) return;
          final completed = state.processingState == ProcessingState.completed;
          setState(() {
            _previewPlaying = state.playing && !completed;
            if (completed && _previewDuration > Duration.zero) {
              _previewPosition = _previewDuration;
            }
          });
        }),
      );
      _previewSubs.add(
        player.positionStream.listen((pos) {
          if (!mounted) return;
          setState(() => _previewPosition = pos);
        }),
      );
      _previewSubs.add(
        player.durationStream.listen((dur) {
          if (!mounted || dur == null) return;
          setState(() => _previewDuration = dur);
        }),
      );

      Duration? loadedDuration;
      try {
        loadedDuration = await player.setFilePath(videoPath);
      } catch (_) {
        final localMp3 = await AudioOfflineManager.instance.getLocalFilePath(
          reciterId,
          widget.surahNumber,
          widget.ayahNumber,
        );
        if (localMp3 != null && localMp3.isNotEmpty) {
          loadedDuration = await player.setFilePath(localMp3);
        }
      }

      if (!mounted || _previewPlayer != player) return;
      if (loadedDuration != null) {
        setState(() => _previewDuration = loadedDuration!);
        unawaited(player.play().catchError((_) {}));
      }
    } catch (_) {
      // في بيئات الاختبار أو المنصات التي لا تدعم مشغل الصوت المحلي، نكتفي بالعرض البصري دون خطأ
    }
  }

  Future<void> _togglePreviewPlayback() async {
    final player = _previewPlayer;
    if (player == null) return;
    try {
      if (_previewPlaying) {
        await player.pause();
      } else {
        if (player.processingState == ProcessingState.completed ||
            (_previewDuration > Duration.zero &&
                _previewPosition >= _previewDuration)) {
          await player.seek(Duration.zero);
        }
        await player.play();
      }
    } catch (_) {}
  }

  Future<void> _seekPreview(Duration target) async {
    final player = _previewPlayer;
    if (player == null) return;
    try {
      await player.seek(target);
    } catch (_) {}
  }

  void _selectMode(_ShareMode mode) {
    if (_isBusy || _mode == mode) return;
    if (mode == _ShareMode.image) {
      unawaited(_pausePreviewAudio());
    }
    setState(() {
      _mode = mode;
      _errorText = null;
    });
  }

  void _exitVideoPreviewToEdit() {
    if (_isBusy) return;
    _disposePreviewPlayer();
    setState(() {
      _readyVideo = null;
      _readyVideoFrameBytes = null;
      _readyProgressRect = null;
      _readyReciterName = null;
      _readyReciterShortName = null;
      _previewPlaying = false;
      _previewPosition = Duration.zero;
      _previewDuration = Duration.zero;
      _errorText = null;
    });
  }

  Future<void> _shareAsImage() async {
    if (_isBusy) return;
    final boundary =
        _imageCardBoundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return;

    final ui.Image image = boundary.toImageSync(pixelRatio: 3.0);
    setState(() {
      _isExportingImage = true;
      _errorText = null;
    });

    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = byteData?.buffer.asUint8List();
      if (bytes == null || bytes.isEmpty) return;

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

  /// الخطوة الأولى للفيديو: تجهيز ملف MP4 بالتصميم السينمائي الخاص وعرضه للمستخدم قبل المشاركة
  Future<void> _prepareVideoPreview() async {
    if (_isBusy) return;
    final boundary =
        _videoCardBoundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return;

    // إيقاف تلاوة المصحف الحالية مؤقتاً كي لا تتداخل مع صوت معاينة الفيديو
    if (QuranAudioController.instance.isActivelyPlaying) {
      unawaited(QuranAudioController.instance.pause().catchError((_) {}));
    }

    // قياس موقع شريط التقدّم الإسلامي النسبي (0..1) داخل البطاقة لتحريكه بدقة داخل MP4 والمعاينة
    List<double>? progressRect;
    final slotBox =
        _videoProgressSlotKey.currentContext?.findRenderObject() as RenderBox?;
    if (slotBox != null &&
        boundary.size.width > 0 &&
        boundary.size.height > 0) {
      final topLeft = slotBox.localToGlobal(Offset.zero, ancestor: boundary);
      progressRect = <double>[
        (topLeft.dx / boundary.size.width).clamp(0.0, 1.0),
        (topLeft.dy / boundary.size.height).clamp(0.0, 1.0),
        (slotBox.size.width / boundary.size.width).clamp(0.0, 1.0),
        (slotBox.size.height / boundary.size.height).clamp(0.0, 1.0),
      ];
    }

    // التقاط بدقة فائقة (4x) قبل أي setState لتبقى الخطوط العربية والزخارف حادة تماماً داخل الفيديو
    final ui.Image image = boundary.toImageSync(pixelRatio: 4.0);
    final reciter = QuranAudioController.instance.reciter;
    setState(() {
      _isPreparingVideo = true;
      _videoStatusLabel = 'جاري تحميل الصوت...';
      _errorText = null;
    });

    try {
      final byteDataFuture = image.toByteData(format: ui.ImageByteFormat.png);
      final audioFuture = AudioOfflineManager.instance.fetchAyahAudioBytes(
        reciter,
        widget.surahNumber,
        widget.ayahNumber,
      );

      final byteData = await byteDataFuture;
      image.dispose();
      final pngBytes = byteData?.buffer.asUint8List();
      final audioBytes = await audioFuture;

      if (pngBytes == null || pngBytes.isEmpty) {
        if (mounted) {
          setState(() => _errorText = 'تعذر تجهيز تصميم الآية للفيديو.');
        }
        return;
      }
      if (audioBytes == null || audioBytes.isEmpty) {
        if (mounted) {
          setState(
            () => _errorText =
                'تعذر تحميل صوت الآية — تأكد من الاتصال بالإنترنت أو شاركها كصورة.',
          );
        }
        return;
      }

      if (mounted) {
        setState(() => _videoStatusLabel = 'جاري تجهيز الفيديو بجودة عالية...');
      }

      final fileName =
          'ayah_${widget.surahNumber}_${widget.ayahNumber}_${reciter.id}.mp4';
      final composed = await ShareService.composeVideo(
        imageBytes: pngBytes,
        audioBytes: audioBytes,
        fileName: fileName,
        bgColor: AyahVideoCard.videoBgColorValue,
        progressRect: progressRect,
      );

      if (!mounted) return;
      if (composed == null) {
        setState(
          () => _errorText =
              'تجهيز الفيديو غير مدعوم على هذا الجهاز حالياً؛ يمكنك المشاركة كصورة.',
        );
        return;
      }

      setState(() {
        _readyVideo = composed;
        _readyVideoFrameBytes = pngBytes;
        _readyProgressRect = progressRect;
        _readyReciterName = reciter.nameAr;
        _readyReciterShortName = reciter.shortNameAr;
      });

      unawaited(
        _initAndPlayPreviewAudio(
          videoPath: composed.filePath,
          reciterId: reciter.id,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPreparingVideo = false;
          _videoStatusLabel = null;
        });
      }
    }
  }

  /// الخطوة الثانية: مشاركة ملف الفيديو الجاهز فوراً بعد معاينته
  Future<void> _shareReadyVideo() async {
    final video = _readyVideo;
    if (_isBusy || video == null) return;

    await _pausePreviewAudio();
    if (!mounted) return;

    setState(() {
      _isSharingReadyVideo = true;
      _errorText = null;
    });

    try {
      final reciterShort = _readyReciterShortName ?? '';
      final subject = reciterShort.isEmpty
          ? _subject
          : '$_subject • $reciterShort';
      final shared = await ShareService.shareVideoFile(
        filePath: video.filePath,
        subject: subject,
        caption: _formattedText,
        anchorPosition: widget.anchorPosition,
      );

      if (!mounted) return;
      if (shared) {
        _disposePreviewPlayer();
        Navigator.of(context).pop();
        widget.onShareCompleted?.call(ShareOutcome.shared);
      } else {
        setState(
          () => _errorText = 'تعذر فتح نافذة مشاركة الفيديو؛ حاول مرة أخرى.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharingReadyVideo = false);
      }
    }
  }

  Future<void> _shareAsText() async {
    if (_isBusy) return;
    final outcome = await ShareService.shareText(
      _formattedText,
      subject: _subject,
      anchorPosition: widget.anchorPosition,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onShareCompleted?.call(outcome);
  }

  static String _formatBytesAr(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).round();
      return '${toArabicDigits(kb)} ك.ب';
    }
    final mb = bytes / (1024 * 1024);
    final formatted = mb.toStringAsFixed(1);
    return '$formatted م.ب';
  }

  static String _formatDuration(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 36000);
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customColors = context.colors;
    final audioController = QuranAudioController.instance;
    final isVideoReady =
        _mode == _ShareMode.video &&
        _readyVideo != null &&
        _readyVideoFrameBytes != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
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
                  isVideoReady
                      ? Icons.play_circle_filled_rounded
                      : Icons.share_rounded,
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
                      isVideoReady ? 'معاينة الفيديو قبل المشاركة' : 'مشاركة الآية',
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
                onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 2. محوّل النوع بين «صورة» و«فيديو» (بتصميم مخصص لكل منهما)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: customColors.pillBg.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: customColors.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ModeTabButton(
                    key: const ValueKey('share_mode_image'),
                    icon: Icons.image_rounded,
                    label: 'صورة',
                    selected: _mode == _ShareMode.image,
                    enabled: !_isBusy,
                    activeBg: customColors.navActive,
                    inactiveText: customColors.textSecondary,
                    onTap: () => _selectMode(_ShareMode.image),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ModeTabButton(
                    key: const ValueKey('share_mode_video'),
                    icon: Icons.videocam_rounded,
                    label: 'فيديو بالصوت',
                    selected: _mode == _ShareMode.video,
                    enabled: !_isBusy,
                    activeBg: customColors.navActive,
                    inactiveText: customColors.textSecondary,
                    onTap: () => _selectMode(_ShareMode.video),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 3. منطقة المعاينة: بطاقة الصورة أو بطاقة الفيديو السينمائية أو مشغل المعاينة الجاهز
          Flexible(
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _mode == _ShareMode.image
                      ? RepaintBoundary(
                          key: _imageCardBoundaryKey,
                          child: AyahShareCard(
                            key: const ValueKey('ayah_share_card_preview'),
                            surahNumber: widget.surahNumber,
                            surahName: widget.surahName,
                            ayahNumber: widget.ayahNumber,
                            ayahText: widget.ayahText,
                            pageNumber: widget.pageNumber,
                            quranFont: widget.quranFont,
                          ),
                        )
                      : isVideoReady
                      ? _VideoPreviewPlayerCard(
                          key: const ValueKey('video_preview_player'),
                          frameBytes: _readyVideoFrameBytes!,
                          progressRect: _readyProgressRect,
                          sizeLabel: _formatBytesAr(_readyVideo!.sizeBytes),
                          isPlaying: _previewPlaying,
                          position: _previewPosition,
                          duration: _previewDuration,
                          positionText: _formatDuration(_previewPosition),
                          durationText: _formatDuration(_previewDuration),
                          onTogglePlay: _togglePreviewPlayback,
                          onSeek: _seekPreview,
                        )
                      : ListenableBuilder(
                          listenable: audioController,
                          builder: (context, _) {
                            return RepaintBoundary(
                              key: _videoCardBoundaryKey,
                              child: AyahVideoCard(
                                key: const ValueKey('ayah_video_card_preview'),
                                surahNumber: widget.surahNumber,
                                surahName: widget.surahName,
                                ayahNumber: widget.ayahNumber,
                                ayahText: widget.ayahText,
                                reciterName: audioController.reciter.nameAr,
                                quranFont: widget.quranFont,
                                progressSlotKey: _videoProgressSlotKey,
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),
          ),

          // 4. شريط القارئ (يظهر في وضع الفيديو قبل التجهيز أو كملخص عند الجاهزية)
          if (_mode == _ShareMode.video && !isVideoReady) ...[
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: audioController,
              builder: (context, _) {
                final reciter = audioController.reciter;
                return Material(
                  color: customColors.pillBg.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: const ValueKey('share_video_reciter_btn'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: _isBusy
                        ? null
                        : () => showReciterPickerSheet(
                            context,
                            currentPage: widget.pageNumber,
                            currentSurahNumber: widget.surahNumber,
                          ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: customColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.record_voice_over_rounded,
                            size: 17,
                            color: customColors.navActive,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'صوت الفيديو: ${reciter.nameAr}',
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: customColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'تغيير',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: customColors.navActive,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ] else if (isVideoReady && _readyReciterName != null) ...[
            const SizedBox(height: 8),
            Text(
              'بصوت: $_readyReciterName • الفيديو جاهز للمشاركة',
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: customColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],

          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorText!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],

          const SizedBox(height: 10),

          // 5. أزرار الإجراء حسب الوضع والمرحلة
          if (_mode == _ShareMode.image)
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    key: const ValueKey('share_as_image_btn'),
                    onPressed: _isBusy ? null : _shareAsImage,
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
                      _isExportingImage ? 'جاري التجهيز...' : 'مشاركة كصورة',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    key: const ValueKey('share_as_text_btn'),
                    onPressed: _isBusy ? null : _shareAsText,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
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
            )
          else if (!isVideoReady)
            FilledButton.icon(
              key: const ValueKey('prepare_video_btn'),
              onPressed: _isBusy ? null : _prepareVideoPreview,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isPreparingVideo
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.play_circle_outline_rounded, size: 20),
              label: Text(
                _videoStatusLabel ?? 'تجهيز وعرض الفيديو',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    key: const ValueKey('share_ready_video_btn'),
                    onPressed: _isBusy ? null : _shareReadyVideo,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _isSharingReadyVideo
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.share_rounded, size: 19),
                    label: Text(
                      _isSharingReadyVideo ? 'جاري المشاركة...' : 'مشاركة الفيديو',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    key: const ValueKey('edit_video_btn'),
                    onPressed: _isBusy ? null : _exitVideoPreviewToEdit,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text(
                      'تعديل',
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

/// زر تبويب محوّل وضع المشاركة (صورة / فيديو)
class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.activeBg,
    required this.inactiveText,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final Color activeBg;
  final Color inactiveText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? activeBg : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? Colors.white : inactiveText,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : inactiveText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// مشغل عرض الفيديو الجاهز داخل النافذة قبل الضغط على مشاركة
class _VideoPreviewPlayerCard extends StatelessWidget {
  const _VideoPreviewPlayerCard({
    super.key,
    required this.frameBytes,
    required this.progressRect,
    required this.sizeLabel,
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.positionText,
    required this.durationText,
    required this.onTogglePlay,
    required this.onSeek,
  });

  final Uint8List frameBytes;
  final List<double>? progressRect;
  final String sizeLabel;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final String positionText;
  final String durationText;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final liveFraction = maxMs > 0
        ? (position.inMilliseconds / maxMs).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: const Color(AyahVideoCard.videoBgColorValue),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFD8B568).withValues(alpha: 0.55),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4002100C),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // إطار الفيديو المصوّر مع شريط التقدّم الإسلامي الحي المتزامن مع التلاوة
          Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                onTap: onTogglePlay,
                child: Image.memory(
                  frameBytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
              // شريط التقدّم الإسلامي الحي فوق موقعه الدقيق على البطاقة ليطابق تماماً حركة الفيديو المُصدّر
              if (progressRect != null && progressRect!.length == 4)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;
                      if (w <= 0 || h <= 0) return const SizedBox.shrink();
                      final left = progressRect![0] * w;
                      final top = progressRect![1] * h;
                      final barW = progressRect![2] * w;
                      final barH = progressRect![3] * h;
                      return Stack(
                        children: [
                          Positioned(
                            left: left,
                            top: top,
                            width: barW,
                            height: barH,
                            child: IslamicVideoProgressBar(
                              key: const ValueKey(
                                'video_preview_islamic_progress_overlay',
                              ),
                              progress: liveFraction,
                              height: barH,
                              onProgressChanged: maxMs > 0
                                  ? (frac) => onSeek(
                                      Duration(
                                        milliseconds: (frac * maxMs).round(),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              // شارة "فيديو جاهز • MP4 HD" أعلى الإطار
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC041A14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFD8B568).withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        sizeLabel.isEmpty
                            ? 'فيديو جاهز • MP4 HD'
                            : 'فيديو جاهز • MP4 HD • $sizeLabel',
                        style: const TextStyle(
                          color: Color(0xFFFAF6EE),
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // أيقونة تشغيل شفافة وسط الإطار عندما يكون الفيديو متوقفاً مؤقتاً
              if (!isPlaying)
                Material(
                  color: const Color(0xB8041A14),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTogglePlay,
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFD8B568),
                          width: 1.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 36,
                        color: Color(0xFFEBD398),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          // شريط تحكم التشغيل السفلي بشريط تقدّم إسلامي ذهبي تفاعلي
          Container(
            color: const Color(0xFF031712),
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 8),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('video_preview_play_btn'),
                    tooltip: isPlaying ? 'إيقاف مؤقت' : 'تشغيل المعاينة',
                    onPressed: onTogglePlay,
                    icon: Icon(
                      isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_filled_rounded,
                      size: 30,
                      color: const Color(0xFFEBD398),
                    ),
                  ),
                  Text(
                    positionText,
                    style: const TextStyle(
                      color: Color(0xFFFAF6EE),
                      fontSize: 11.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: IslamicVideoProgressBar(
                      key: const ValueKey('video_preview_scrubber'),
                      progress: liveFraction,
                      height: 22,
                      showCapsuleBackground: false,
                      onProgressChanged: maxMs > 0
                          ? (frac) => onSeek(
                              Duration(milliseconds: (frac * maxMs).round()),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    durationText,
                    style: const TextStyle(
                      color: Color(0xFFB5C7C0),
                      fontSize: 11.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
