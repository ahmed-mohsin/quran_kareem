import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/storage/user_settings_storage.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../audio/quran_audio_controller.dart';
import '../../data/quran_api_service.dart';
import '../../data/quran_repository.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';
import '../../data/tafsir_offline_manager.dart';
import 'mushaf_page_card.dart';
import 'quran_playlist_sheet.dart';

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
    this.onShareAyah,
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
  final VoidCallback? onShareAyah;

  @override
  Widget build(BuildContext context) {
    const double bubbleHeight = 68.0;
    const double pointerHeight = 7.0;
    const double pointerWidth = 14.0;
    const double horizontalMargin = 8.0;

    final maxBubbleWidth = math.max(
      260.0,
      containerSize.width - horizontalMargin * 2,
    );
    final bubbleWidth = math.min(
      onShareAyah != null ? 364.0 : 316.0,
      maxBubbleWidth,
    );
    final isCompactBubble = bubbleWidth < 350.0;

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
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompactBubble ? 5 : 8,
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
                        compact: isCompactBubble,
                        onTap: onToggleHifz,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_bookmark'),
                        icon: isBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: 'علامة',
                        active: isBookmarked,
                        compact: isCompactBubble,
                        onTap: onToggleBookmark,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_play'),
                        icon: Icons.play_arrow_rounded,
                        label: 'قراءة',
                        compact: isCompactBubble,
                        onTap: onPlayAyah,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_tafsir'),
                        icon: Icons.menu_book_rounded,
                        label: 'تفسير',
                        compact: isCompactBubble,
                        onTap: onOpenTafsir,
                      ),
                      _AyahPopoverButton(
                        buttonKey: const ValueKey('ayah_action_copy'),
                        icon: Icons.copy_rounded,
                        label: 'نسخ',
                        compact: isCompactBubble,
                        onTap: onCopyAyah,
                      ),
                      if (onShareAyah != null)
                        _AyahPopoverButton(
                          buttonKey: const ValueKey('ayah_action_share'),
                          icon: Icons.share_rounded,
                          label: 'مشاركة',
                          compact: isCompactBubble,
                          onTap: onShareAyah!,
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
    this.compact = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final accent = active ? mushafColors.ornamentGold : customColors.navActive;
    final circleSize = compact ? 31.0 : 34.0;

    return Tooltip(
      message: label,
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 2 : 4,
            vertical: 2,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: circleSize,
                height: circleSize,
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
                child: Icon(icon, size: compact ? 16 : 17, color: accent),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 10.0 : 10.5,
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
  AyahTapSelection selection, {
  bool? initialFollowPlayingAyah,
}) {
  final layout = ResponsiveScope.of(context);
  final fontController = FontScaleScope.of(context);
  final responsiveController = ResponsiveScope.controllerOf(context);
  final screenSize = MediaQuery.sizeOf(context);

  if (screenSize.width >= 640) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final mediaSize = MediaQuery.sizeOf(dialogContext);
        final maxWidth = math.min(mediaSize.width * 0.90, 1280.0);
        final maxHeight = math.min(mediaSize.height * 0.88, 960.0);

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: SizedBox(
            width: maxWidth,
            height: maxHeight,
            child: FontScaleScope(
              controller: fontController,
              child: ResponsiveScope(
                info: layout,
                controller: responsiveController,
                child: _AyahTafsirBody(
                  selection: selection,
                  initialFollowPlayingAyah: initialFollowPlayingAyah,
                ),
              ),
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
        heightFactor: 0.90,
        child: FontScaleScope(
          controller: fontController,
          child: ResponsiveScope(
            info: layout,
            controller: responsiveController,
            child: _AyahTafsirBody(
              selection: selection,
              initialFollowPlayingAyah: initialFollowPlayingAyah,
            ),
          ),
        ),
      );
    },
  );
}

class _AyahTafsirBody extends StatefulWidget {
  const _AyahTafsirBody({
    required this.selection,
    this.initialFollowPlayingAyah,
  });

  final AyahTapSelection selection;
  final bool? initialFollowPlayingAyah;

  @override
  State<_AyahTafsirBody> createState() => _AyahTafsirBodyState();
}

class _AyahTafsirBodyState extends State<_AyahTafsirBody>
    with SingleTickerProviderStateMixin {
  late AyahTapSelection _currentSelection = widget.selection;
  late final TabController _tabController;
  final Map<TafsirSource, String> _loadedTexts = <TafsirSource, String>{};
  final Set<TafsirSource> _loadingSources = <TafsirSource>{};
  final Set<TafsirSource> _failedSources = <TafsirSource>{};
  bool _copiedFeedback = false;
  late bool _followPlayingAyah;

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
    _followPlayingAyah =
        widget.initialFollowPlayingAyah ??
        UserSettingsStorage.instance.tafsirFollowAudio;

    final playingAyah = QuranAudioController.instance.currentAyah;
    if (_followPlayingAyah && playingAyah != null) {
      _currentSelection = AyahTapSelection(
        pageNumber: playingAyah.pageNumber,
        surahNumber: playingAyah.surahNumber,
        surahName: playingAyah.surahName,
        ayah: playingAyah.ayah,
        globalTapPosition: _currentSelection.globalTapPosition,
      );
    }

    final savedName = UserSettingsStorage.instance.tafsirSourceName;
    final savedIndex = savedName == null
        ? -1
        : TafsirSource.values.indexWhere((source) => source.name == savedName);
    final initialIndex = savedIndex >= 0 ? savedIndex : 0;

    _tabController = TabController(
      length: TafsirSource.values.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(_onTabChanged);
    TafsirOfflineManager.instance.addListener(_onOfflineManagerChanged);
    QuranAudioController.instance.addListener(_onAudioChanged);
    _loadSource(TafsirSource.values[_tabController.index]);
  }

  @override
  void dispose() {
    QuranAudioController.instance.removeListener(_onAudioChanged);
    TafsirOfflineManager.instance.removeListener(_onOfflineManagerChanged);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onAudioChanged() {
    if (!mounted) return;
    if (_followPlayingAyah) {
      final playing = QuranAudioController.instance.currentAyah;
      if (playing != null) {
        final playingKey = '${playing.surahNumber}:${playing.ayah.number}';
        if (playingKey != _currentSelection.key) {
          _navigateToAyah(playing, fromAudioSync: true);
          return;
        }
      }
    }
    setState(() {});
  }

  void _toggleFollowPlayingAyah() {
    final nextValue = !_followPlayingAyah;
    setState(() => _followPlayingAyah = nextValue);
    unawaited(UserSettingsStorage.instance.setTafsirFollowAudio(nextValue));

    if (nextValue) {
      final playing = QuranAudioController.instance.currentAyah;
      if (playing != null) {
        final playingKey = '${playing.surahNumber}:${playing.ayah.number}';
        if (playingKey != _currentSelection.key) {
          _navigateToAyah(playing, fromAudioSync: true);
        }
      }
    }
  }

  void _onOfflineManagerChanged() {
    if (!mounted) return;
    final activeSource = TafsirSource.values[_tabController.index];
    if (_failedSources.contains(activeSource) &&
        _isSourceOfflineForCurrentSurah(
          TafsirOfflineManager.instance,
          activeSource,
        )) {
      _loadSource(activeSource, forceRetry: true);
    }
  }

  bool _isSourceOfflineForCurrentSurah(
    TafsirOfflineManager manager,
    TafsirSource source,
  ) {
    if (source == TafsirSource.shaarawy) {
      return manager.isShaarawySurahDownloaded(_currentSelection.surahNumber);
    }
    return manager.isDownloaded(source);
  }

  Future<void> _startOfflineDownload(TafsirSource source) async {
    final manager = TafsirOfflineManager.instance;
    final bool ok;
    if (source == TafsirSource.shaarawy) {
      final surahNum = _currentSelection.surahNumber;
      final verseCount = SurahIndexData.allSurahs[surahNum - 1].versesCount;
      ok = await manager.downloadShaarawySurah(surahNum, verseCount);
    } else {
      ok = await manager.downloadFullTafsir(source);
    }

    if (!mounted) return;
    if (ok) {
      _failedSources.remove(source);
      await _loadSource(source, forceRetry: true);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'لم يكتمل التحميل، تأكد من الاتصال بالإنترنت وأعد المحاولة.',
            ),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _onTabChanged() {
    final index = _tabController.index;
    final source = TafsirSource.values[index];
    unawaited(UserSettingsStorage.instance.setTafsirSourceName(source.name));
    _loadSource(source);
  }

  void _navigateToAyah(
    AyahSearchResult target, {
    bool fromAudioSync = false,
  }) {
    setState(() {
      if (!fromAudioSync && _followPlayingAyah) {
        _followPlayingAyah = false;
      }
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
    final isWide = MediaQuery.sizeOf(context).width >= 820;
    final audio = QuranAudioController.instance;
    final hasActiveAudio = audio.hasActiveSession;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isWide ? 26 : 18,
          isWide ? 14 : 8,
          isWide ? 26 : 18,
          16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. العنوان الثابت بالأعلى + زر متابعة التلاوة الصوتية تلقائياً
            Row(
              children: [
                Icon(Icons.menu_book_rounded, color: customColors.navActive),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'التفسير • ${selection.surahName} (${toArabicDigits(selection.ayah.number)})',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: _followPlayingAyah
                      ? 'إيقاف متابعة الآية المتلوة تلقائياً'
                      : 'عرض ومتابعة الآية التي تُتلى حالياً',
                  child: InkWell(
                    key: const ValueKey('tafsir_follow_audio_btn'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: _toggleFollowPlayingAyah,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _followPlayingAyah
                            ? customColors.navActive.withValues(alpha: 0.14)
                            : customColors.chipBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _followPlayingAyah
                              ? customColors.navActive
                              : customColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _followPlayingAyah
                                ? Icons.graphic_eq_rounded
                                : Icons.headphones_rounded,
                            size: 15,
                            color: _followPlayingAyah
                                ? customColors.navActive
                                : customColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _followPlayingAyah && audio.isPlaying
                                ? 'الآية المتلوة'
                                : 'متابعة التلاوة',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _followPlayingAyah
                                  ? customColors.navActive
                                  : customColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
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
            if (_followPlayingAyah) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: customColors.navActive.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: customColors.navActive.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      hasActiveAudio
                          ? Icons.record_voice_over_rounded
                          : Icons.headphones_rounded,
                      size: 15,
                      color: customColors.navActive,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        hasActiveAudio
                            ? 'يتابع التلاوة الآن • ${audio.reciter.shortNameAr}'
                            : 'اضغط تشغيل لمتابعة التفسير مع التلاوة تلقائياً',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: customColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (hasActiveAudio)
                      FilledButton.tonalIcon(
                        key: const ValueKey('tafsir_audio_play_pause_btn'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => audio.togglePlayPause(),
                        icon: Icon(
                          audio.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 16,
                        ),
                        label: Text(
                          audio.isPlaying ? 'إيقاف' : 'استئناف',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      )
                    else
                      FilledButton.tonalIcon(
                        key: const ValueKey('tafsir_audio_start_btn'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          final activeSurah = audio.currentAyah?.surahNumber;
                          if (audio.hasActiveSession &&
                              activeSurah != null &&
                              activeSurah != selection.surahNumber) {
                            unawaited(
                              showAyahPlayChoiceSheet(
                                context,
                                surahNumber: selection.surahNumber,
                                surahName: selection.surahName,
                                ayahNumber: selection.ayah.number,
                              ),
                            );
                            return;
                          }
                          unawaited(
                            audio.playAyah(
                              surahNumber: selection.surahNumber,
                              ayahNumber: selection.ayah.number,
                              exitPlaylist: !audio.isPlaylistMode,
                            ),
                          );
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 16),
                        label: const Text(
                          'تشغيل',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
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
            ListenableBuilder(
              listenable: TafsirOfflineManager.instance,
              builder: (context, _) {
                final offlineManager = TafsirOfflineManager.instance;
                return TabBar(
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(source.shortLabelAr),
                            if (_isSourceOfflineForCurrentSurah(
                              offlineManager,
                              source,
                            )) ...[
                              const SizedBox(width: 5),
                              Icon(
                                Icons.offline_pin_rounded,
                                size: 14,
                                color: customColors.navActive,
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),

            // 4. محتوى التفسير المتغير حسب التبويب المختار
            Expanded(
              child: ListenableBuilder(
                listenable: TafsirOfflineManager.instance,
                builder: (context, _) {
                  return TabBarView(
                    controller: _tabController,
                    children: [
                      for (final source in TafsirSource.values)
                        _buildTabContent(context, source),
                    ],
                  );
                },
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
    final offlineManager = TafsirOfflineManager.instance;
    final isLoading = _loadingSources.contains(source);
    final text = _loadedTexts[source];
    final hasError = _failedSources.contains(source);
    final isOffline = _isSourceOfflineForCurrentSurah(offlineManager, source);
    final isDownloading = offlineManager.isDownloading(source);
    final promptDismissed = offlineManager.isPromptDismissed(source);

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
              if (!isOffline && !isDownloading && promptDismissed)
                IconButton(
                  tooltip: 'تحميل للعمل بدون إنترنت',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _startOfflineDownload(source),
                  icon: Icon(
                    Icons.download_for_offline_outlined,
                    size: 20,
                    color: customColors.navActive,
                  ),
                ),
              if (text != null)
                IconButton(
                  tooltip: _copiedFeedback ? 'تم النسخ' : 'نسخ التفسير',
                  onPressed: () => _copyTafsir(source, text),
                  icon: Icon(
                    _copiedFeedback ? Icons.check_rounded : Icons.copy_rounded,
                    size: 19,
                    color: customColors.navActive,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _buildOfflineStatusBanner(context, source),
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

  Widget _buildOfflineStatusBanner(BuildContext context, TafsirSource source) {
    final customColors = context.colors;
    final theme = Theme.of(context);
    final manager = TafsirOfflineManager.instance;
    final progress = manager.progressFor(source);

    if (progress != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: customColors.pillBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: customColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'جارٍ تحميل «${source.shortLabelAr}» للعمل بدون إنترنت... (${toArabicDigits(progress.completed)} / ${toArabicDigits(progress.total)} • ${toArabicDigits(progress.percentage)}٪)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: customColors.navActive,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => manager.cancelDownload(source),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('إلغاء'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.fraction,
                minHeight: 5,
              ),
            ),
          ],
        ),
      );
    }

    if (_isSourceOfflineForCurrentSurah(manager, source)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: customColors.pillBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: customColors.cardBorder),
        ),
        child: Row(
          children: [
            Icon(
              Icons.offline_pin_rounded,
              size: 17,
              color: customColors.navActive,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                source == TafsirSource.shaarawy
                    ? '${_currentSelection.surahName} متاحة بدون إنترنت'
                    : 'متاح بدون إنترنت',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: customColors.navActive,
                ),
              ),
            ),
            IconButton(
              key: ValueKey('tafsir_delete_offline_${source.name}'),
              tooltip: 'حذف النسخة المحفوظة',
              visualDensity: VisualDensity.compact,
              onPressed: () => manager.deleteDownloadedTafsir(source),
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: customColors.textMuted,
              ),
            ),
          ],
        ),
      );
    }

    if (manager.isPromptDismissed(source)) {
      return const SizedBox.shrink();
    }

    final promptText = source == TafsirSource.shaarawy
        ? 'هل تريد تحميل ${_currentSelection.surahName} للشيخ الشعراوي للعمل بدون إنترنت؟'
        : 'هل تريد تحميل «${source.shortLabelAr}» للعمل بدون إنترنت؟ (${source.estimatedSizeAr})';

    return Container(
      key: ValueKey('tafsir_download_banner_${source.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: customColors.cardElevatedBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: customColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.download_for_offline_outlined,
                size: 18,
                color: customColors.navActive,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  promptText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: customColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                key: ValueKey('tafsir_download_btn_${source.name}'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _startOfflineDownload(source),
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('تحميل أوفلاين'),
              ),
              TextButton(
                key: ValueKey('tafsir_dismiss_prompt_${source.name}'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => manager.dismissPrompt(source),
                child: const Text('أونلاين فقط'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
