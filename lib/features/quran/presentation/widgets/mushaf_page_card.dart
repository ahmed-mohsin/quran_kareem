import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../../../core/theme/quran_font_family.dart';
import '../../data/sample_mushaf_pages.dart';
import '../controllers/quran_reader_controller.dart';

/// بيانات الآية المحددة عند النقر عليها في صفحة المصحف مع موضع النقر العالمي
@immutable
class AyahTapSelection {
  const AyahTapSelection({
    required this.pageNumber,
    required this.surahNumber,
    required this.surahName,
    required this.ayah,
    required this.globalTapPosition,
  });

  final int pageNumber;
  final int surahNumber;
  final String surahName;
  final AyahItem ayah;
  final Offset globalTapPosition;

  String get key => QuranReaderController.ayahKey(surahNumber, ayah.number);
}

/// تصميم الصفحة الواحدة للمصحف الشريف يتكيف تلقائياً مع أي حجم شاشة ويدعم الصفحات متعددة السور والنقر على كل آية
class MushafPageCard extends StatefulWidget {
  const MushafPageCard({
    super.key,
    required this.pageData,
    required this.isRightPage,
    this.onAyahTap,
    this.selectedAyahKey,
    this.highlightedAyahKey,
    this.playingAyahKey,
    this.playingBasmalahSurahNumber,
    this.bookmarkedAyahKeys = const <String>{},
    this.savedAyahKeys = const <String>{},
  });

  final MushafPageData pageData;
  final bool isRightPage;
  final ValueChanged<AyahTapSelection>? onAyahTap;
  final String? selectedAyahKey;
  final String? highlightedAyahKey;
  final String? playingAyahKey;
  final int? playingBasmalahSurahNumber;
  final Set<String> bookmarkedAyahKeys;
  final Set<String> savedAyahKeys;

  @override
  State<MushafPageCard> createState() => _MushafPageCardState();
}

class _MushafPageCardState extends State<MushafPageCard> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _scrollViewKey = GlobalKey();
  final Map<int, GlobalKey> _sectionTextKeys = <int, GlobalKey>{};

  GlobalKey _keyForSection(int index) =>
      _sectionTextKeys.putIfAbsent(index, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _scheduleScrollSync(pageChanged: true);
  }

  @override
  void didUpdateWidget(covariant MushafPageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pageChanged =
        oldWidget.pageData.pageNumber != widget.pageData.pageNumber;
    final activeChanged =
        oldWidget.playingAyahKey != widget.playingAyahKey ||
        oldWidget.highlightedAyahKey != widget.highlightedAyahKey;

    if (pageChanged) {
      // عند تقليب الصفحة: العودة فوراً إلى أعلى الصفحة الجديدة قبل أي تمرير لاحق
      if (_scrollController.hasClients && _scrollController.offset != 0.0) {
        _scrollController.jumpTo(0.0);
      }
      _scheduleScrollSync(pageChanged: true);
    } else if (activeChanged) {
      _scheduleScrollSync(pageChanged: false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleScrollSync({required bool pageChanged}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncScrollToActiveAyah(pageChanged: pageChanged);
    });
  }

  void _syncScrollToActiveAyah({required bool pageChanged}) {
    if (!_scrollController.hasClients) return;

    if (pageChanged && _scrollController.offset != 0.0) {
      _scrollController.jumpTo(0.0);
    }

    final targetKey = widget.playingAyahKey ?? widget.highlightedAyahKey;
    if (targetKey == null) return;

    int? matchedSectionIdx;
    int? matchedVerseIdx;
    for (int s = 0; s < widget.pageData.sections.length; s++) {
      final section = widget.pageData.sections[s];
      for (int v = 0; v < section.verses.length; v++) {
        final key = QuranReaderController.ayahKey(
          section.surahNumber,
          section.verses[v].number,
        );
        if (key == targetKey) {
          matchedSectionIdx = s;
          matchedVerseIdx = v;
          break;
        }
      }
      if (matchedSectionIdx != null) break;
    }

    if (matchedSectionIdx == null || matchedVerseIdx == null) return;

    // أول آية في الصفحة -> عرض رأس الصفحة بالكامل (اسم السورة والبسملة وبداية الآيات)
    if (matchedSectionIdx == 0 && matchedVerseIdx == 0) {
      if (_scrollController.offset > 0.0) {
        if (pageChanged) {
          _scrollController.jumpTo(0.0);
        } else {
          unawaited(
            _scrollController.animateTo(
              0.0,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
            ),
          );
        }
      }
      return;
    }

    final position = _scrollController.position;
    if (position.maxScrollExtent <= 0.0) return;

    final sectionTextObj = _sectionTextKeys[matchedSectionIdx]
        ?.currentContext
        ?.findRenderObject();
    final viewportObj = _scrollViewKey.currentContext?.findRenderObject();
    if (sectionTextObj is! RenderParagraph || viewportObj is! RenderBox) {
      return;
    }

    final quranFont = FontScaleScope.of(context).quranFont;
    final section = widget.pageData.sections[matchedSectionIdx];
    final charRange = _findAyahCharRange(section, targetKey, quranFont);
    if (charRange == null) return;

    final boxes = sectionTextObj.getBoxesForSelection(
      TextSelection(baseOffset: charRange.start, extentOffset: charRange.end),
    );
    if (boxes.isEmpty) return;

    final boxTop = boxes.first.top;
    final boxBottom = boxes.last.bottom;
    final topInViewport = sectionTextObj
        .localToGlobal(Offset(0, boxTop), ancestor: viewportObj)
        .dy;
    final bottomInViewport = sectionTextObj
        .localToGlobal(Offset(0, boxBottom), ancestor: viewportObj)
        .dy;

    final viewportHeight = position.viewportDimension;
    const edgePadding = 24.0;
    if (topInViewport >= edgePadding &&
        bottomInViewport <= viewportHeight - edgePadding) {
      return;
    }

    final currentOffset = _scrollController.offset;
    final ayahTopInContent = currentOffset + topInViewport;
    final targetOffset = (ayahTopInContent - viewportHeight * 0.24).clamp(
      0.0,
      position.maxScrollExtent,
    );

    if ((targetOffset - currentOffset).abs() <= 2.0) return;

    unawaited(
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  static ({int start, int end})? _findAyahCharRange(
    MushafPageSection section,
    String targetKey,
    QuranFontFamily quranFont,
  ) {
    int offset = 0;
    for (final ayah in section.verses) {
      final sajdaMark = ayah.isSajda ? '۩ ' : '';
      final displayText = quranFont == QuranFontFamily.uthmanicWarsh
          ? ayah.text.replaceAll('\u0671', '\u0627')
          : ayah.text;
      final verseText = '$displayText ';
      final badgeText = '$sajdaMark﴿${toArabicDigits(ayah.number)}﴾ ';
      final start = offset;
      final end = offset + verseText.length + badgeText.length;
      final key = QuranReaderController.ayahKey(
        section.surahNumber,
        ayah.number,
      );
      if (key == targetKey) {
        return (start: start, end: end);
      }
      offset = end;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    final fontController = FontScaleScope.of(context);
    final fontScale = fontController.scale;
    final quranFont = fontController.quranFont;
    final pageData = widget.pageData;

    return ColoredBox(
      color: mushafColors.paperBackground,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final scale = (h / 720.0).clamp(0.54, 1.38);
          final outerPad = (12.0 * scale).clamp(6.0, 20.0);
          final isOpeningPage =
              pageData.pageNumber == 1 || pageData.pageNumber == 2;

          // تكييف حجم الخط المبدئي حسب كثافة النص في الصفحة (١٥ سطراً مقابل الصفحات القصيرة)
          final textLen = pageData.totalTextLength;
          final sectionCount = pageData.sections.length;
          final double baseFontSize;
          if (isOpeningPage || textLen < 320) {
            baseFontSize = 22.5 * scale;
          } else if (sectionCount >= 3 || textLen > 1250) {
            baseFontSize = 14.2 * scale;
          } else if (textLen > 750 || sectionCount == 2) {
            baseFontSize = 15.8 * scale;
          } else {
            baseFontSize = 18.2 * scale;
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              widget.isRightPage ? outerPad * 1.15 : outerPad * 0.85,
              outerPad * 0.85,
              widget.isRightPage ? outerPad * 0.85 : outerPad * 1.15,
              outerPad * 0.85,
            ),
            child: Column(
              children: [
                // 1. الشريط العلوي (الجزء يميناً، اسم السورة يساراً)
                _PageTopHeader(pageData: pageData, scale: scale),
                SizedBox(height: 6 * scale),

                // 2. الإطار الزخرفي الداخلي لآيات المصحف (يدعم سورة واحدة أو عدة سور في الصفحة)
                Expanded(
                  child: CustomPaint(
                    painter: _MushafOrnateFramePainter(
                      borderColor: mushafColors.frameBorder,
                      accentGold: mushafColors.ornamentGold,
                      accentPrimary: mushafColors.ornamentPrimary,
                      isOpeningPage: isOpeningPage,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: (w * 0.055).clamp(10.0, 32.0),
                        vertical: (12.0 * scale).clamp(6.0, 22.0),
                      ),
                      child: Center(
                        child: SingleChildScrollView(
                          key: _scrollViewKey,
                          controller: _scrollController,
                          physics: fontScale > 1.05
                              ? const ClampingScrollPhysics()
                              : const NeverScrollableScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: isOpeningPage
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (
                                int i = 0;
                                i < pageData.sections.length;
                                i++
                              ) ...[
                                if (i > 0) SizedBox(height: 10 * scale),
                                _PageSectionBlock(
                                  pageNumber: pageData.pageNumber,
                                  section: pageData.sections[i],
                                  textKey: _keyForSection(i),
                                  scale: scale,
                                  fontScale: fontScale,
                                  baseFontSize: baseFontSize,
                                  isCentered: isOpeningPage,
                                  quranFont: quranFont,
                                  selectedAyahKey: widget.selectedAyahKey,
                                  highlightedAyahKey: widget.highlightedAyahKey,
                                  playingAyahKey: widget.playingAyahKey,
                                  playingBasmalahSurahNumber:
                                      widget.playingBasmalahSurahNumber,
                                  bookmarkedAyahKeys: widget.bookmarkedAyahKeys,
                                  savedAyahKeys: widget.savedAyahKeys,
                                  onAyahTap: widget.onAyahTap,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 6 * scale),
                // 3. رقم الصفحة الزخرفي بالأسفل
                _PageNumberMedallion(
                  pageNumber: pageData.pageNumber,
                  scale: scale,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PageSectionBlock extends StatelessWidget {
  const _PageSectionBlock({
    required this.pageNumber,
    required this.section,
    required this.textKey,
    required this.scale,
    required this.fontScale,
    required this.baseFontSize,
    required this.isCentered,
    required this.quranFont,
    required this.selectedAyahKey,
    required this.highlightedAyahKey,
    required this.playingAyahKey,
    required this.playingBasmalahSurahNumber,
    required this.bookmarkedAyahKeys,
    required this.savedAyahKeys,
    required this.onAyahTap,
  });

  final int pageNumber;
  final MushafPageSection section;
  final GlobalKey textKey;
  final double scale;
  final double fontScale;
  final double baseFontSize;
  final bool isCentered;
  final QuranFontFamily quranFont;
  final String? selectedAyahKey;
  final String? highlightedAyahKey;
  final String? playingAyahKey;
  final int? playingBasmalahSurahNumber;
  final Set<String> bookmarkedAyahKeys;
  final Set<String> savedAyahKeys;
  final ValueChanged<AyahTapSelection>? onAyahTap;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    final isBasmalahPlaying =
        playingBasmalahSurahNumber == section.surahNumber;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (section.showSurahHeader) ...[
          _SurahOrnamentBanner(
            surahName: section.surahName,
            scale: scale,
          ),
          SizedBox(height: 6 * scale),
        ],
        if (section.showBasmalah) ...[
          DecoratedBox(
            decoration: isBasmalahPlaying
                ? BoxDecoration(
                    color: mushafColors.ornamentPrimary.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(10),
                  )
                : const BoxDecoration(),
            child: Text(
              quranFont == QuranFontFamily.uthmanicWarsh
                  ? 'بِسۡمِ اللَّهِ الرَّحۡمَٰنِ الرَّحِيمِ'
                  : 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isBasmalahPlaying
                    ? mushafColors.ornamentPrimary
                    : mushafColors.verseText,
                fontFamily: quranFont.fontFamily,
                fontSize:
                    (baseFontSize * 1.04 * fontScale * quranFont.sizeMultiplier)
                        .clamp(12.5, 42.0),
                height: 1.65,
                fontWeight: FontWeight.w400,
                fontFamilyFallback: AppTheme.quranFontFallback,
              ),
            ),
          ),
          SizedBox(height: 6 * scale),
        ],
        _InteractiveVersesText(
          pageNumber: pageNumber,
          surahNumber: section.surahNumber,
          surahName: section.surahName,
          verses: section.verses,
          textKey: textKey,
          isCentered: isCentered,
          fontSize: baseFontSize * fontScale,
          quranFont: quranFont,
          selectedAyahKey: selectedAyahKey,
          highlightedAyahKey: highlightedAyahKey,
          playingAyahKey: isBasmalahPlaying ? null : playingAyahKey,
          bookmarkedAyahKeys: bookmarkedAyahKeys,
          savedAyahKeys: savedAyahKeys,
          onAyahTap: onAyahTap,
        ),
      ],
    );
  }
}

class _PageTopHeader extends StatelessWidget {
  const _PageTopHeader({required this.pageData, required this.scale});

  final MushafPageData pageData;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    final textStyle = TextStyle(
      color: mushafColors.ornamentPrimary,
      fontSize: (12.5 * scale).clamp(10.0, 15.0),
      fontWeight: FontWeight.w700,
      fontFamilyFallback: AppTheme.uiFontFallback,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'الجزء ${toArabicDigits(pageData.juzNumber)}',
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
          Flexible(
            child: Text(
              'الحزب ${toArabicDigits(pageData.hizbNumber)}',
              overflow: TextOverflow.ellipsis,
              style: textStyle.copyWith(
                color: mushafColors.ornamentGold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Flexible(
            child: Text(
              pageData.headerSurahsLabel,
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
        ],
      ),
    );
  }
}

class _SurahOrnamentBanner extends StatelessWidget {
  const _SurahOrnamentBanner({
    required this.surahName,
    required this.scale,
  });

  final String surahName;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: (6 * scale).clamp(4.0, 10.0),
        horizontal: 14,
      ),
      decoration: BoxDecoration(
        color: mushafColors.surahHeaderFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: mushafColors.ornamentGold, width: 1.3),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.brightness_low_rounded,
            size: (15 * scale).clamp(11.0, 19.0),
            color: mushafColors.ornamentGold,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              surahName,
              overflow: TextOverflow.ellipsis,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
              style: TextStyle(
                color: mushafColors.ornamentPrimary,
                fontFamily: 'NotoNaskhArabic',
                fontSize: (16.5 * scale).clamp(12.5, 21.5),
                fontWeight: FontWeight.w400,
                height: 1.28,
                fontFamilyFallback: AppTheme.uiFontFallback,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Icon(
            Icons.brightness_low_rounded,
            size: (15 * scale).clamp(11.0, 19.0),
            color: mushafColors.ornamentGold,
          ),
        ],
      ),
    );
  }
}

/// نص الآيات التفاعلي: يدعم النقر على كل آية على حدة مع إبراز الآية المحددة أو المحفوظة
class _InteractiveVersesText extends StatefulWidget {
  const _InteractiveVersesText({
    required this.pageNumber,
    required this.surahNumber,
    required this.surahName,
    required this.verses,
    required this.textKey,
    required this.isCentered,
    required this.fontSize,
    required this.quranFont,
    required this.selectedAyahKey,
    required this.highlightedAyahKey,
    required this.playingAyahKey,
    required this.bookmarkedAyahKeys,
    required this.savedAyahKeys,
    required this.onAyahTap,
  });

  final int pageNumber;
  final int surahNumber;
  final String surahName;
  final List<AyahItem> verses;
  final GlobalKey textKey;
  final bool isCentered;
  final double fontSize;
  final QuranFontFamily quranFont;
  final String? selectedAyahKey;
  final String? highlightedAyahKey;
  final String? playingAyahKey;
  final Set<String> bookmarkedAyahKeys;
  final Set<String> savedAyahKeys;
  final ValueChanged<AyahTapSelection>? onAyahTap;

  @override
  State<_InteractiveVersesText> createState() => _InteractiveVersesTextState();
}

class _InteractiveVersesTextState extends State<_InteractiveVersesText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    _syncRecognizers();
  }

  @override
  void didUpdateWidget(covariant _InteractiveVersesText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber ||
        oldWidget.surahNumber != widget.surahNumber ||
        oldWidget.verses.length != widget.verses.length ||
        oldWidget.surahName != widget.surahName ||
        oldWidget.onAyahTap != widget.onAyahTap) {
      _syncRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _syncRecognizers() {
    _disposeRecognizers();
    if (widget.onAyahTap == null) return;

    for (final ayah in widget.verses) {
      final recognizer = TapGestureRecognizer()
        ..onTapUp = (details) {
          widget.onAyahTap?.call(
            AyahTapSelection(
              pageNumber: widget.pageNumber,
              surahNumber: widget.surahNumber,
              surahName: widget.surahName,
              ayah: ayah,
              globalTapPosition: details.globalPosition,
            ),
          );
        };
      _recognizers.add(recognizer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    final effectiveSize = widget.fontSize.clamp(12.0, 50.0);

    final verseSpans = <InlineSpan>[];
    for (int i = 0; i < widget.verses.length; i++) {
      final ayah = widget.verses[i];
      final key = QuranReaderController.ayahKey(
        widget.surahNumber,
        ayah.number,
      );
      final isSelected = widget.selectedAyahKey == key;
      final isHighlighted = widget.highlightedAyahKey == key;
      final isPlaying = widget.playingAyahKey == key;
      final isBookmarked = widget.bookmarkedAyahKeys.contains(key);
      final isSaved = widget.savedAyahKeys.contains(key);
      final recognizer = i < _recognizers.length ? _recognizers[i] : null;

      final Color? highlightBg = isPlaying
          ? mushafColors.ornamentPrimary.withValues(alpha: 0.24)
          : isSelected
          ? mushafColors.ornamentPrimary.withValues(alpha: 0.16)
          : isHighlighted
          ? mushafColors.ornamentGold.withValues(alpha: 0.28)
          : isSaved
          ? mushafColors.ornamentGold.withValues(alpha: 0.10)
          : null;

      final sajdaMark = ayah.isSajda ? '۩ ' : '';
      final displayText = widget.quranFont == QuranFontFamily.uthmanicWarsh
          ? ayah.text.replaceAll('\u0671', '\u0627')
          : ayah.text;

      verseSpans.add(
        TextSpan(
          recognizer: recognizer,
          style: highlightBg != null
              ? TextStyle(backgroundColor: highlightBg)
              : null,
          children: [
            TextSpan(text: '$displayText ', recognizer: recognizer),
            TextSpan(
              text: '$sajdaMark﴿${toArabicDigits(ayah.number)}﴾ ',
              recognizer: recognizer,
              style: TextStyle(
                color: isPlaying
                    ? mushafColors.ornamentPrimary
                    : (isBookmarked || isSaved)
                    ? mushafColors.ornamentGold
                    : mushafColors.verseNumberBadge,
                fontSize: effectiveSize * 0.84,
                fontWeight: (isPlaying || isBookmarked || isSaved)
                    ? FontWeight.w900
                    : FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Text.rich(
      key: widget.textKey,
      TextSpan(
        style: TextStyle(
          fontFamily: widget.quranFont.fontFamily,
          color: mushafColors.verseText,
          fontSize: (effectiveSize * widget.quranFont.sizeMultiplier).clamp(
            11.5,
            54.0,
          ),
          height: widget.quranFont.lineHeight,
          fontFamilyFallback: AppTheme.quranFontFallback,
        ),
        children: verseSpans,
      ),
      textDirection: TextDirection.rtl,
      textAlign: widget.isCentered ? TextAlign.center : TextAlign.justify,
    );
  }
}

class _PageNumberMedallion extends StatelessWidget {
  const _PageNumberMedallion({required this.pageNumber, required this.scale});

  final int pageNumber;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final mushafColors = MushafThemeColors.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: (14 * scale).clamp(10.0, 20.0),
        vertical: (2.5 * scale).clamp(2.0, 5.0),
      ),
      decoration: BoxDecoration(
        color: mushafColors.surahHeaderFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: mushafColors.frameBorder),
      ),
      child: Text(
        toArabicDigits(pageNumber),
        style: TextStyle(
          color: mushafColors.ornamentPrimary,
          fontSize: (12.5 * scale).clamp(10.0, 15.0),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// رسام الإطار الزخرفي الهندسي لصفحة المصحف
class _MushafOrnateFramePainter extends CustomPainter {
  const _MushafOrnateFramePainter({
    required this.borderColor,
    required this.accentGold,
    required this.accentPrimary,
    required this.isOpeningPage,
  });

  final Color borderColor;
  final Color accentGold;
  final Color accentPrimary;
  final bool isOpeningPage;

  @override
  void paint(Canvas canvas, Size size) {
    final outerRect = Offset.zero & size;
    final innerRect = outerRect.deflate(5.0);

    final outerPaint = Paint()
      ..color = accentGold.withValues(alpha: isOpeningPage ? 0.85 : 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isOpeningPage ? 2.0 : 1.4;

    final innerPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, const Radius.circular(8)),
      outerPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(innerRect, const Radius.circular(5)),
      innerPaint,
    );

    final ornamentPaint = Paint()
      ..color = accentPrimary.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;

    const corners = [
      Offset(5, 5),
      Offset(-5, 5),
      Offset(5, -5),
      Offset(-5, -5),
    ];
    for (final c in corners) {
      final dx = c.dx > 0 ? c.dx : size.width + c.dx;
      final dy = c.dy > 0 ? c.dy : size.height + c.dy;
      canvas.drawCircle(Offset(dx, dy), 3.0, ornamentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MushafOrnateFramePainter oldDelegate) {
    return borderColor != oldDelegate.borderColor ||
        accentGold != oldDelegate.accentGold ||
        accentPrimary != oldDelegate.accentPrimary ||
        isOpeningPage != oldDelegate.isOpeningPage;
  }
}
