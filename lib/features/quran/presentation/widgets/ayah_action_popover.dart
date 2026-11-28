import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../data/quran_api_service.dart';
import '../../data/quran_repository.dart';
import '../../data/sample_mushaf_pages.dart';
import 'mushaf_page_card.dart';

/// القائمة العرضية العائمة لخيارات الآية (تظهر مباشرة فوق الآية عند الضغط عليها)
/// بنفس تصميم الكبسولة الدائرية والمثلث المؤشر للأسفل (أو للأعلى عند الحافة العلوية).
class AyahActionPopoverOverlay extends StatelessWidget {
  const AyahActionPopoverOverlay({
    super.key,
    required this.localAnchor,
    required this.containerSize,
    required this.selection,
    required this.isBookmarked,
    required this.isSavedForHifz,
    required this.onDismiss,
    required this.onToggleHifz,
    required this.onToggleBookmark,
    required this.onPlayAyah,
    required this.onOpenTafsir,
    required this.onCopyAyah,
  });

  final Offset localAnchor;
  final Size containerSize;
  final AyahTapSelection selection;
  final bool isBookmarked;
  final bool isSavedForHifz;
  final VoidCallback onDismiss;
  final VoidCallback onToggleHifz;
  final VoidCallback onToggleBookmark;
  final VoidCallback onPlayAyah;
  final VoidCallback onOpenTafsir;
  final VoidCallback onCopyAyah;

  @override
  Widget build(BuildContext context) {
    const double bubbleHeight = 68.0;
    const double pointerHeight = 7.0;
    const double pointerWidth = 14.0;
    const double horizontalMargin = 10.0;

    final maxBubbleWidth = math.max(
      240.0,
      containerSize.width - horizontalMargin * 2,
    );
    final bubbleWidth = math.min(316.0, maxBubbleWidth);

    final double rawLeft = localAnchor.dx - (bubbleWidth / 2);
    final double bubbleLeft = rawLeft.clamp(
      horizontalMargin,
      math.max(
        horizontalMargin,
        containerSize.width - bubbleWidth - horizontalMargin,
      ),
    );

    final bool showBelow =
        localAnchor.dy < (bubbleHeight + pointerHeight + 24.0);
    final double totalHeight = bubbleHeight + pointerHeight;
    final double topPos = showBelow
        ? (localAnchor.dy + 14.0).clamp(
            8.0,
            math.max(8.0, containerSize.height - totalHeight - 8.0),
          )
        : (localAnchor.dy - totalHeight - 12.0).clamp(
            8.0,
            math.max(8.0, containerSize.height - totalHeight - 8.0),
          );

    final double pointerLeftInBubble =
        (localAnchor.dx - bubbleLeft - pointerWidth / 2).clamp(
          18.0,
          math.max(18.0, bubbleWidth - 18.0 - pointerWidth),
        );

    final customColors = context.colors;

    return Positioned(
      left: bubbleLeft,
      top: topPos,
      width: bubbleWidth,
      child: TapRegion(
        onTapOutside: (_) => onDismiss(),
        child: TweenAnimationBuilder<double>(
          key: ValueKey('ayah_popover_${selection.key}'),
          tween: Tween(begin: 0.84, end: 1.0),
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutBack,
          builder: (context, value, child) {
            return Opacity(
              opacity: value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: value,
                alignment: showBelow
                    ? Alignment.topCenter
                    : Alignment.bottomCenter,
                child: child,
              ),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showBelow)
                Padding(
                  padding: EdgeInsets.only(left: pointerLeftInBubble),
                  child: CustomPaint(
                    size: const Size(pointerWidth, pointerHeight),
                    painter: _AyahPopoverPointerPainter(
                      fillColor: customColors.cardElevatedBg,
                      borderColor: customColors.navActive.withValues(
                        alpha: 0.45,
                      ),
                      pointsUp: true,
                    ),
                  ),
                ),
              Material(
                key: const ValueKey('ayah_action_popover'),
                color: customColors.cardElevatedBg,
                elevation: 10,
                shadowColor: customColors.shadowColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(
                    color: customColors.navActive.withValues(alpha: 0.45),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_hifz'),
                        icon: isSavedForHifz
                            ? Icons.bookmark_added_rounded
                            : Icons.turned_in_not_rounded,
                        label: 'حفظ',
                        active: isSavedForHifz,
                        onTap: onToggleHifz,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_bookmark'),
                        icon: isBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: 'علامة',
                        active: isBookmarked,
                        onTap: onToggleBookmark,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_play'),
                        icon: Icons.play_arrow_rounded,
                        label: 'قراءة',
                        onTap: onPlayAyah,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_tafsir'),
                        icon: Icons.menu_book_rounded,
                        label: 'تفسير',
                        onTap: onOpenTafsir,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_copy'),
                        icon: Icons.copy_rounded,
                        label: 'نسخ',
                        onTap: onCopyAyah,
                      ),
                    ],
                  ),
                ),
              ),
              if (!showBelow)
                Padding(
                  padding: EdgeInsets.only(left: pointerLeftInBubble),
                  child: CustomPaint(
                    size: const Size(pointerWidth, pointerHeight),
                    painter: _AyahPopoverPointerPainter(
                      fillColor: customColors.cardElevatedBg,
                      borderColor: customColors.navActive.withValues(
                        alpha: 0.45,
                      ),
                      pointsUp: false,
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

class _AyahPopoverButton extends StatelessWidget {
  const _AyahPopoverButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final accent = active ? mushafColors.ornamentGold : customColors.navActive;

    return Tooltip(
      message: label,
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: active
                      ? mushafColors.ornamentGold.withValues(alpha: 0.16)
                      : customColors.chipBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: active
                        ? mushafColors.ornamentGold
                        : customColors.cardBorder,
                  ),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: active ? accent : customColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AyahPopoverPointerPainter extends CustomPainter {
  const _AyahPopoverPointerPainter({
    required this.fillColor,
    required this.borderColor,
    required this.pointsUp,
  });

  final Color fillColor;
  final Color borderColor;
  final bool pointsUp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final borderPath = Path();

    if (pointsUp) {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..close();
      borderPath
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height);
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close();
      borderPath
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0);
    }

    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      borderPath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _AyahPopoverPointerPainter oldDelegate) {
    return fillColor != oldDelegate.fillColor ||
        borderColor != oldDelegate.borderColor ||
        pointsUp != oldDelegate.pointsUp;
  }
}

/// نافذة التفسير المتجاوبة متعددة التبويبات (الميسر، الشعراوي، السعدي، ابن كثير، الجلالين، القرطبي، الطبري، الوسيط)
Future<void> showAyahTafsirSheet(
  BuildContext context,
  AyahTapSelection selection,
) {
  final layout = ResponsiveScope.of(context);
  final fontController = FontScaleScope.of(context);
  final responsiveController = ResponsiveScope.controllerOf(context);

  if (layout.screenSize.width >= 720) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 680),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: FontScaleScope(
            controller: fontController,
            child: ResponsiveScope(
              info: layout,
              controller: responsiveController,
              child: _AyahTafsirBody(selection: selection),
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
        heightFactor: 0.84,
        child: FontScaleScope(
          controller: fontController,
          child: ResponsiveScope(
            info: layout,
            controller: responsiveController,
            child: _AyahTafsirBody(selection: selection),
          ),
        ),
      );
    },
  );
}

class _AyahTafsirBody extends StatefulWidget {
  const _AyahTafsirBody({required this.selection});

  final AyahTapSelection selection;

  @override
  State<_AyahTafsirBody> createState() => _AyahTafsirBodyState();
}

class _AyahTafsirBodyState extends State<_AyahTafsirBody>
    with SingleTickerProviderStateMixin {
  static int _lastSelectedTabIndex = 0;

  late AyahTapSelection _currentSelection = widget.selection;
  late final TabController _tabController;
  final Map<TafsirSource, String> _loadedTexts = <TafsirSource, String>{};
  final Set<TafsirSource> _loadingSources = <TafsirSource>{};
  final Set<TafsirSource> _failedSources = <TafsirSource>{};
  bool _copiedFeedback = false;

  AyahSearchResult? get _previousAyah =>
      QuranRepository.instance.getAdjacentAyah(
        surahNumber: _currentSelection.surahNumber,
        ayahNumber: _currentSelection.ayah.number,
        delta: -1,
      );

  AyahSearchResult? get _nextAyah => QuranRepository.instance.getAdjacentAyah(
    surahNumber: _currentSelection.surahNumber,
    ayahNumber: _currentSelection.ayah.number,
    delta: 1,
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: TafsirSource.values.length,
      vsync: this,
      initialIndex: _lastSelectedTabIndex.clamp(
        0,
        TafsirSource.values.length - 1,
      ),
    );
    _tabController.addListener(_onTabChanged);
    _loadSource(TafsirSource.values[_tabController.index]);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    final index = _tabController.index;
    _lastSelectedTabIndex = index;
    _loadSource(TafsirSource.values[index]);
  }

  void _navigateToAyah(AyahSearchResult target) {
    setState(() {
      _currentSelection = AyahTapSelection(
        pageNumber: target.pageNumber,
        surahNumber: target.surahNumber,
        surahName: target.surahName,
        ayah: target.ayah,
        globalTapPosition: _currentSelection.globalTapPosition,
      );
      _loadedTexts.clear();
      _loadingSources.clear();
      _failedSources.clear();
      _copiedFeedback = false;
    });
    _loadSource(TafsirSource.values[_tabController.index]);
  }

  Future<void> _loadSource(
    TafsirSource source, {
    bool forceRetry = false,
  }) async {
    if (_loadedTexts.containsKey(source) || _loadingSources.contains(source)) {
      return;
    }
    if (!forceRetry && _failedSources.contains(source)) return;

    final requestKey = _currentSelection.key;
    final selection = _currentSelection;

    setState(() {
      _loadingSources.add(source);
      _failedSources.remove(source);
    });

    final result = await QuranApiService.instance.fetchTafsir(
      source: source,
      surahNumber: selection.surahNumber,
      ayahNumber: selection.ayah.number,
    );

    if (!mounted || _currentSelection.key != requestKey) return;
    setState(() {
      _loadingSources.remove(source);
      if (result != null && result.isNotEmpty) {
        _loadedTexts[source] = result;
      } else {
        _failedSources.add(source);
      }
    });
  }

  Future<void> _copyTafsir(TafsirSource source, String text) async {
    final selection = _currentSelection;
    final formatted =
        '﴿${selection.ayah.text}﴾ [${selection.surahName}: ${toArabicDigits(selection.ayah.number)}]\n\n${source.fullTitleAr}:\n$text';
    await Clipboard.setData(ClipboardData(text: formatted));
    if (!mounted) return;
    setState(() => _copiedFeedback = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedFeedback = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final quranFont = FontScaleScope.of(context).quranFont;
    final theme = Theme.of(context);
    final selection = _currentSelection;
    final prevAyah = _previousAyah;
    final nextAyah = _nextAyah;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. العنوان الثابت بالأعلى
            Row(
              children: [
                Icon(Icons.menu_book_rounded, color: customColors.navActive),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'التفسير • ${selection.surahName} (${toArabicDigits(selection.ayah.number)})',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 2. صندوق الآية المحددة مع سهمي التنقل يميناً ويساراً
            Container(
              constraints: const BoxConstraints(maxHeight: 118),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: mushafColors.paperSecondaryBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: mushafColors.frameBorder),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey('tafsir_prev_ayah_btn'),
                      tooltip: 'الآية السابقة',
                      visualDensity: VisualDensity.compact,
                      iconSize: 24,
                      color: customColors.navActive,
                      disabledColor: customColors.textMuted.withValues(
                        alpha: 0.35,
                      ),
                      onPressed: prevAyah != null
                          ? () => _navigateToAyah(prevAyah)
                          : null,
                      icon: const Icon(
                        Icons.chevron_right_rounded,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: SingleChildScrollView(
                          key: ValueKey(selection.key),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Text(
                            '${selection.ayah.text} ﴿${toArabicDigits(selection.ayah.number)}﴾',
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: quranFont.fontFamily,
                              color: mushafColors.verseText,
                              fontSize: (18.5 * quranFont.sizeMultiplier).clamp(
                                14.0,
                                24.0,
                              ),
                              height: 1.8,
                              fontFamilyFallback: AppTheme.quranFontFallback,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('tafsir_next_ayah_btn'),
                      tooltip: 'الآية التالية',
                      visualDensity: VisualDensity.compact,
                      iconSize: 24,
                      color: customColors.navActive,
                      disabledColor: customColors.textMuted.withValues(
                        alpha: 0.35,
                      ),
                      onPressed: nextAyah != null
                          ? () => _navigateToAyah(nextAyah)
                          : null,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 3. شريط تبويبات التفاسير (الميسر، الشعراوي، السعدي، ابن كثير، الجلالين، القرطبي، الطبري، الوسيط)
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: customColors.navActive,
              unselectedLabelColor: customColors.textSecondary,
              indicatorColor: customColors.navActive,
              dividerColor: customColors.divider,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              tabs: [
                for (final source in TafsirSource.values)
                  Tab(
                    key: ValueKey('tafsir_tab_${source.name}'),
                    text: source.shortLabelAr,
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // 4. محتوى التفسير المتغير حسب التبويب المختار
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  for (final source in TafsirSource.values)
                    _buildTabContent(context, source),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(BuildContext context, TafsirSource source) {
    final customColors = context.colors;
    final theme = Theme.of(context);
    final isLoading = _loadingSources.contains(source);
    final text = _loadedTexts[source];
    final hasError = _failedSources.contains(source);

    final IconData? badgeIcon = switch (source) {
      TafsirSource.kids => Icons.child_care_rounded,
      TafsirSource.tadabbur => Icons.lightbulb_outline_rounded,
      TafsirSource.wordMeanings => Icons.translate_rounded,
      TafsirSource.shaarawy => Icons.record_voice_over_rounded,
      _ => null,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (badgeIcon != null) ...[
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: customColors.pillBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    badgeIcon,
                    size: 18,
                    color: customColors.navActive,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.fullTitleAr,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: customColors.navActive,
                      ),
                    ),
                    Text(
                      source.authorAr,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: customColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (text != null)
                IconButton(
                  tooltip: _copiedFeedback ? 'تم النسخ' : 'نسخ التفسير',
                  onPressed: () => _copyTafsir(source, text),
                  icon: Icon(
                    _copiedFeedback
                        ? Icons.check_rounded
                        : Icons.copy_rounded,
                    size: 19,
                    color: customColors.navActive,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: LinearProgressIndicator(minHeight: 3),
            )
          else if (text != null)
            SelectableText(
              text,
              textDirection: TextDirection.rtl,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: customColors.textPrimary,
                fontSize: 16,
                height: 1.9,
              ),
            )
          else if (hasError)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: customColors.cardElevatedBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: customColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تعذر جلب ${source.fullTitleAr} حالياً. تأكد من الاتصال بالإنترنت وأعد المحاولة.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: customColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _loadSource(source, forceRetry: true),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
