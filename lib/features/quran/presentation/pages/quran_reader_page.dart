import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme_mode.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/utils/share_service.dart';
import '../../../../core/widgets/anchored_sub_icons_button.dart';
import '../../../../core/widgets/page_flip/mushaf_book_view.dart';
import '../../../settings/presentation/widgets/quick_display_sheet.dart';
import '../../audio/audio_offline_manager.dart';
import '../../audio/quran_audio_controller.dart';
import '../../data/quran_repository.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';
import '../controllers/quran_reader_controller.dart';
import '../widgets/ayah_action_popover.dart';
import '../widgets/ayah_share_image_sheet.dart';
import '../widgets/mushaf_page_card.dart';
import '../widgets/quran_audio_mini_player.dart';
import '../widgets/quran_audio_sheets.dart';
import '../widgets/quran_playlist_sheet.dart';
import '../widgets/quran_search_view.dart';
import '../widgets/surah_index_view.dart';

/// شاشة قراءة القرآن الكريم الرئيسية:
/// - تدعم النقر على أي آية لإبرازها وإظهار قائمة عرضية عائمة بخيارات (حفظ، علامة، قراءة، تفسير، نسخ).
/// - تدعم التحكم في حجم الخط عبر (+ / -)، عجلة الماوس، والقرص أو السحب القطري (بالوراب) من منتصف الشاشة.
/// - تدعم شريط أيقونات تفاعلي يظهر فوق كل أيقونة فيه مجموعة من الأيقونات الفرعية عند الضغط عليها.
class QuranReaderPage extends StatefulWidget {
  const QuranReaderPage({super.key, required this.readerController});

  final QuranReaderController readerController;

  @override
  State<QuranReaderPage> createState() => _QuranReaderPageState();
}

class _QuranReaderPageState extends State<QuranReaderPage> {
  final MushafBookController _bookController = MushafBookController();
  final FocusNode _keyboardFocusNode = FocusNode();
  final GlobalKey _readerStackKey = GlobalKey();
  Timer? _hudTimer;
  String? _statusHudText;
  IconData _statusHudIcon = Icons.text_fields_rounded;
  AyahTapSelection? _selectedAyah;
  String? _lastSyncedAudioAyahKey;
  int? _lastSyncedAudioPage;

  @override
  void initState() {
    super.initState();
    QuranAudioController.instance.addListener(_onAudioControllerChanged);
  }

  @override
  void dispose() {
    QuranAudioController.instance.removeListener(_onAudioControllerChanged);
    _hudTimer?.cancel();
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  bool _isPageVisibleInCurrentView(
    int targetPage,
    int currentPage, {
    required bool isDualPage,
  }) {
    if (isDualPage) {
      final spreadStart = (currentPage - 1) ~/ 2 * 2 + 1;
      final spreadEnd = (spreadStart + 1).clamp(
        1,
        SampleMushafRepository.totalMushafPages,
      );
      return targetPage >= spreadStart && targetPage <= spreadEnd;
    }
    return targetPage == currentPage;
  }

  void _onAudioControllerChanged() {
    if (!mounted) return;
    final audio = QuranAudioController.instance;

    final notice = audio.statusNotice;
    if (notice != null) {
      audio.clearStatusNotice();
      _showStatusHud(notice, icon: Icons.bedtime_rounded);
    }

    final currentAyah = audio.currentAyah;
    if (currentAyah == null) {
      _lastSyncedAudioAyahKey = null;
      _lastSyncedAudioPage = null;
      return;
    }

    final ayahKey = audio.activeAyahKey;
    if (ayahKey == _lastSyncedAudioAyahKey) {
      // تحديثات التقدم الزمني لنفس الآية لا تسحب المستخدم عن السورة التي يتصفحها حالياً
      return;
    }

    final prevAudioPage = _lastSyncedAudioPage;
    _lastSyncedAudioAyahKey = ayahKey;
    _lastSyncedAudioPage = currentAyah.pageNumber;

    if (audio.autoFlipPage && audio.isPlaying) {
      final layout = ResponsiveScope.of(context);
      final currentPage = widget.readerController.currentPage;
      final targetPage = currentAyah.pageNumber;

      // نقلب الصفحة تلقائياً عند بدء التلاوة أو إذا كان المستخدم يتابع صفحة التلاوة السابقة،
      // أما إن تصفح سورة أخرى أثناء استمرار الصوت فنبقيه في صفحته دون إرجاعه قسراً.
      final wasFollowingPreviousPage =
          prevAudioPage == null ||
          _isPageVisibleInCurrentView(
            prevAudioPage,
            currentPage,
            isDualPage: layout.isDualPage,
          );
      if (wasFollowingPreviousPage &&
          !_isPageVisibleInCurrentView(
            targetPage,
            currentPage,
            isDualPage: layout.isDualPage,
          )) {
        widget.readerController.goToPage(targetPage);
      }
    }
  }

  void _showStatusHud(
    String text, {
    IconData icon = Icons.text_fields_rounded,
  }) {
    _hudTimer?.cancel();
    setState(() {
      _statusHudText = text;
      _statusHudIcon = icon;
    });
    _hudTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() => _statusHudText = null);
      }
    });
  }

  void _triggerFontHud() {
    final pct = FontScaleScope.of(context).percentage;
    _showStatusHud(
      'حجم الخط ${toArabicDigits(pct)}٪',
      icon: Icons.text_fields_rounded,
    );
  }

  void _clearSelectedAyah() {
    if (_selectedAyah == null) return;
    setState(() => _selectedAyah = null);
  }

  void _openTafsirForCurrentContext(BuildContext context, int currentPage) {
    _clearSelectedAyah();
    final playing = QuranAudioController.instance.currentAyah;
    if (playing != null) {
      showAyahTafsirSheet(
        context,
        AyahTapSelection(
          pageNumber: playing.pageNumber,
          surahNumber: playing.surahNumber,
          surahName: playing.surahName,
          ayah: playing.ayah,
          globalTapPosition: Offset.zero,
        ),
        initialFollowPlayingAyah: true,
      );
      return;
    }

    final pageData = SampleMushafRepository.getPage(currentPage);
    if (pageData.sections.isEmpty || pageData.sections.first.verses.isEmpty) {
      return;
    }
    final sec = pageData.sections.first;
    showAyahTafsirSheet(
      context,
      AyahTapSelection(
        pageNumber: currentPage,
        surahNumber: sec.surahNumber,
        surahName: sec.surahName,
        ayah: sec.verses.first,
        globalTapPosition: Offset.zero,
      ),
    );
  }

  void _handleSelectSearchAyah(AyahSearchResult result) {
    _clearSelectedAyah();
    widget.readerController.goToAyah(
      pageNumber: result.pageNumber,
      surahNumber: result.surahNumber,
      ayahNumber: result.ayah.number,
    );
    _showStatusHud(
      '${result.surahName} • آية ${toArabicDigits(result.ayah.number)}',
      icon: Icons.search_rounded,
    );
  }

  void _handleSelectSurahFromModal(SurahMetadata surah) {
    _clearSelectedAyah();
    widget.readerController.goToSurah(surah);
  }

  void _handleSelectJuzFromModal(JuzMetadata juz) {
    _clearSelectedAyah();
    widget.readerController.goToJuz(juz);
  }

  Future<void> _playCurrentView(int currentPage) async {
    final prefSurah = widget.readerController.preferredPlaySurahNumber;
    final prefAyah = widget.readerController.preferredPlayAyahNumber;
    if (prefSurah != null) {
      await QuranAudioController.instance.playAyah(
        surahNumber: prefSurah,
        ayahNumber: prefAyah ?? 1,
      );
      return;
    }
    await QuranAudioController.instance.playPage(currentPage);
  }

  String _currentViewPlayLabel(int currentPage, MushafPageData pageData) {
    final prefSurah = widget.readerController.preferredPlaySurahNumber;
    if (prefSurah != null) {
      final surah = SurahIndexData.allSurahs[(prefSurah - 1).clamp(0, 113)];
      return 'تشغيل ${surah.fullNameAr}';
    }
    return 'تشغيل ${pageData.surahName} (ص ${toArabicDigits(currentPage)})';
  }

  void _openShareAyahSheet({
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
    required String ayahText,
    required int pageNumber,
    Offset? anchorPosition,
  }) {
    unawaited(
      showAyahShareSheet(
        context: context,
        surahNumber: surahNumber,
        surahName: surahName,
        ayahNumber: ayahNumber,
        ayahText: ayahText,
        pageNumber: pageNumber,
        anchorPosition: anchorPosition,
        onShareCompleted: (outcome) {
          if (!mounted) return;
          _showStatusHud(
            outcome == ShareOutcome.shared
                ? 'جاري مشاركة الآية ${toArabicDigits(ayahNumber)}'
                : 'تم نسخ الآية ${toArabicDigits(ayahNumber)} للمشاركة',
            icon: Icons.share_rounded,
          );
        },
      ),
    );
  }

  void _shareCurrentContext(int currentPage) {
    final playing = QuranAudioController.instance.currentAyah;
    if (playing != null) {
      _openShareAyahSheet(
        surahNumber: playing.surahNumber,
        surahName: playing.surahName,
        ayahNumber: playing.ayah.number,
        ayahText: playing.ayah.text,
        pageNumber: playing.pageNumber,
      );
      return;
    }
    final pageData = SampleMushafRepository.getPage(currentPage);
    if (pageData.sections.isEmpty || pageData.sections.first.verses.isEmpty) {
      return;
    }
    final sec = pageData.sections.first;
    final firstAyah = sec.verses.first;
    _openShareAyahSheet(
      surahNumber: sec.surahNumber,
      surahName: sec.surahName,
      ayahNumber: firstAyah.number,
      ayahText: firstAyah.text,
      pageNumber: currentPage,
    );
  }

  void _openQuranSearch(BuildContext context, int currentSurahNumber) {
    _clearSelectedAyah();
    showQuranSearchModal(
      context: context,
      currentSurahNumber: currentSurahNumber,
      onSelectAyah: _handleSelectSearchAyah,
    );
  }

  void _handleAyahTap(AyahTapSelection selection) {
    widget.readerController.clearHighlightedAyah();
    setState(() {
      if (_selectedAyah?.key == selection.key) {
        _selectedAyah = null;
      } else {
        _selectedAyah = selection;
      }
    });
  }

  Offset _globalToReaderLocal(Offset globalPosition) {
    final box =
        _readerStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return globalPosition;
    return box.globalToLocal(globalPosition);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final fontController = FontScaleScope.of(context);
    final responsiveController = ResponsiveScope.controllerOf(context);
    final isPrimaryModifierPressed =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (isPrimaryModifierPressed &&
        event.logicalKey == LogicalKeyboardKey.keyF) {
      final currentPageData = SampleMushafRepository.getPage(
        widget.readerController.currentPage,
      );
      _openQuranSearch(context, currentPageData.primarySurahNumber);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (widget.readerController.highlightedAyahKey != null) {
        widget.readerController.clearHighlightedAyah();
        return KeyEventResult.handled;
      }
      if (_selectedAyah != null) {
        _clearSelectedAyah();
        return KeyEventResult.handled;
      }
      if (responsiveController.immersiveReading) {
        responsiveController.setImmersiveReading(false);
        return KeyEventResult.handled;
      }
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _clearSelectedAyah();
      _bookController.next();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _clearSelectedAyah();
      _bookController.previous();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.equal ||
        event.logicalKey == LogicalKeyboardKey.numpadAdd) {
      fontController.increase();
      _triggerFontHud();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.minus ||
        event.logicalKey == LogicalKeyboardKey.numpadSubtract) {
      fontController.decrease();
      _triggerFontHud();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.space) {
      _clearSelectedAyah();
      ResponsiveScope.controllerOf(context).toggleImmersiveReading();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final responsiveController = ResponsiveScope.controllerOf(context);
    final themeController = ThemeScope.of(context);
    final fontController = FontScaleScope.of(context);
    final mushafColors = MushafThemeColors.of(context);
    final immersive = responsiveController.immersiveReading;
    final audioController = QuranAudioController.instance;
    final showBottomBar =
        !immersive && responsiveController.showReaderBottomBar;

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.readerController,
        fontController,
        QuranRepository.instance,
        audioController,
        AudioOfflineManager.instance,
      ]),
      builder: (context, _) {
        final currentPage = widget.readerController.currentPage;
        final currentPageData = SampleMushafRepository.getPage(currentPage);
        final spreadStart = (currentPage - 1) ~/ 2 * 2 + 1;
        final spreadEnd = (spreadStart + 1).clamp(
          1,
          SampleMushafRepository.totalMushafPages,
        );

        final pageRangeLabel = layout.isDualPage
            ? 'صفحة ${toArabicDigits(spreadStart)} - ${toArabicDigits(spreadEnd)}'
            : 'صفحة ${toArabicDigits(currentPage)}';

        final playingAyah = audioController.currentAyah;
        final isAudioOnCurrentView =
            playingAyah != null &&
            _isPageVisibleInCurrentView(
              playingAyah.pageNumber,
              currentPage,
              isDualPage: layout.isDualPage,
            );
        final isPlayingOnOtherPage =
            playingAyah != null && !isAudioOnCurrentView;
        final currentViewPlayLabel = _currentViewPlayLabel(
          currentPage,
          currentPageData,
        );

        return Focus(
          focusNode: _keyboardFocusNode,
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: ColoredBox(
            color: mushafColors.deskBackdrop,
            child: SafeArea(
              // في وضع ملء الشاشة يمتد المصحف حتى حواف الشاشة بالكامل
              left: !immersive,
              top: !immersive,
              right: !immersive,
              bottom: !immersive,
              child: Column(
                children: [
                  // 1. مساحة المصحف الشريف + القائمة العرضية العائمة للآية + مؤشر الحالة (HUD)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, readerConstraints) {
                        final selectedAyah = _selectedAyah;

                        return Stack(
                          key: _readerStackKey,
                          alignment: Alignment.topCenter,
                          children: [
                            Padding(
                              padding: immersive
                                  ? EdgeInsets.zero
                                  : EdgeInsets.symmetric(
                                      horizontal:
                                          layout.foldable.isVerticalSeparation
                                          ? 6.0
                                          : layout.horizontalPadding * 0.65,
                                      vertical: 10.0,
                                    ),
                              child: MushafBookView(
                                controller: _bookController,
                                totalPages:
                                    SampleMushafRepository.totalMushafPages,
                                currentPage: currentPage,
                                spreadMode: layout.mushafSpreadMode,
                                spineGap: layout.bookSpineGap,
                                fillAvailableSpace: immersive,
                                currentFontScale: fontController.scale,
                                onFontScaleChanged: (newScale) {
                                  fontController.setScale(newScale);
                                  _triggerFontHud();
                                },
                                onCenterTap: () {
                                  if (_selectedAyah != null) {
                                    _clearSelectedAyah();
                                  } else if (widget
                                          .readerController
                                          .highlightedAyahKey !=
                                      null) {
                                    widget.readerController
                                        .clearHighlightedAyah();
                                  } else {
                                    responsiveController
                                        .toggleImmersiveReading();
                                  }
                                },
                                onPageChanged: (page) {
                                  _clearSelectedAyah();
                                  widget.readerController.goToPage(page);
                                },
                                pageBuilder:
                                    (
                                      context,
                                      pageNumber, {
                                      required isRightPage,
                                    }) {
                                      final data =
                                          SampleMushafRepository.getPage(
                                            pageNumber,
                                          );
                                      return MushafPageCard(
                                        pageData: data,
                                        isRightPage: isRightPage,
                                        selectedAyahKey: selectedAyah?.key,
                                        highlightedAyahKey: widget
                                            .readerController
                                            .highlightedAyahKey,
                                        playingAyahKey:
                                            audioController.activeAyahKey,
                                        playingBasmalahSurahNumber:
                                            audioController
                                                .playingBasmalahSurahNumber,
                                        bookmarkedAyahKeys: widget
                                            .readerController
                                            .bookmarkedAyahKeys,
                                        savedAyahKeys: widget
                                            .readerController
                                            .savedAyahKeys,
                                        onAyahTap: _handleAyahTap,
                                      );
                                    },
                              ),
                            ),

                            // القائمة العرضية العائمة فوق الآية المحددة (حفظ، علامة، قراءة، تفسير، نسخ)
                            if (selectedAyah != null)
                              AyahActionPopoverOverlay(
                                localAnchor: _globalToReaderLocal(
                                  selectedAyah.globalTapPosition,
                                ),
                                containerSize: readerConstraints.biggest,
                                selection: selectedAyah,
                                isBookmarked: widget.readerController
                                    .isBookmarked(
                                      selectedAyah.surahNumber,
                                      selectedAyah.ayah.number,
                                    ),
                                isSavedForHifz: widget.readerController
                                    .isSavedForHifz(
                                      selectedAyah.surahNumber,
                                      selectedAyah.ayah.number,
                                    ),
                                onDismiss: _clearSelectedAyah,
                                onToggleHifz: () {
                                  final added = widget.readerController
                                      .toggleSavedForHifz(
                                        selectedAyah.surahNumber,
                                        selectedAyah.ayah.number,
                                      );
                                  _clearSelectedAyah();
                                  _showStatusHud(
                                    added
                                        ? 'تمت إضافة الآية ${toArabicDigits(selectedAyah.ayah.number)} للحفظ'
                                        : 'تمت إزالة الآية من الحفظ',
                                    icon: added
                                        ? Icons.bookmark_added_rounded
                                        : Icons.turned_in_not_rounded,
                                  );
                                },
                                onToggleBookmark: () {
                                  final added = widget.readerController
                                      .toggleBookmark(
                                        selectedAyah.surahNumber,
                                        selectedAyah.ayah.number,
                                      );
                                  _clearSelectedAyah();
                                  _showStatusHud(
                                    added
                                        ? 'تم وضع علامة عند الآية ${toArabicDigits(selectedAyah.ayah.number)}'
                                        : 'تمت إزالة العلامة',
                                    icon: added
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                  );
                                },
                                onPlayAyah: () {
                                  final target = selectedAyah;
                                  _clearSelectedAyah();
                                  final activeSurah =
                                      audioController.currentAyah?.surahNumber;
                                  if (audioController.hasActiveSession &&
                                      activeSurah != null &&
                                      activeSurah != target.surahNumber) {
                                    unawaited(
                                      showAyahPlayChoiceSheet(
                                        context,
                                        surahNumber: target.surahNumber,
                                        surahName: target.surahName,
                                        ayahNumber: target.ayah.number,
                                        onPlayedNow: () {
                                          if (!mounted) return;
                                          _showStatusHud(
                                            'جاري تلاوة ${target.surahName} • آية ${toArabicDigits(target.ayah.number)}',
                                            icon: Icons.play_arrow_rounded,
                                          );
                                        },
                                        onAddedToPlaylist: () {
                                          if (!mounted) return;
                                          _showStatusHud(
                                            'تمت إضافة ${target.surahName} إلى قائمة التشغيل',
                                            icon: Icons.playlist_add_check_rounded,
                                          );
                                        },
                                        onOpenPlaylist: () =>
                                            showAudioPlaylistSheet(
                                              context,
                                              currentSurahNumber:
                                                  target.surahNumber,
                                            ),
                                      ),
                                    );
                                    return;
                                  }
                                  unawaited(
                                    audioController.playAyah(
                                      surahNumber: target.surahNumber,
                                      ayahNumber: target.ayah.number,
                                      exitPlaylist:
                                          !audioController.isPlaylistMode,
                                    ),
                                  );
                                  _showStatusHud(
                                    'جاري تلاوة ${target.surahName} • آية ${toArabicDigits(target.ayah.number)}',
                                    icon: Icons.play_arrow_rounded,
                                  );
                                },
                                onOpenTafsir: () {
                                  final target = selectedAyah;
                                  _clearSelectedAyah();
                                  showAyahTafsirSheet(context, target);
                                },
                                onCopyAyah: () async {
                                  final formatted =
                                      '﴿${selectedAyah.ayah.text}﴾ [${selectedAyah.surahName}: ${toArabicDigits(selectedAyah.ayah.number)}]';
                                  _clearSelectedAyah();
                                  await Clipboard.setData(
                                    ClipboardData(text: formatted),
                                  );
                                  if (mounted) {
                                    _showStatusHud(
                                      'تم نسخ الآية ${toArabicDigits(selectedAyah.ayah.number)}',
                                      icon: Icons.copy_rounded,
                                    );
                                  }
                                },
                                onShareAyah: () {
                                  final target = selectedAyah;
                                  _clearSelectedAyah();
                                  _openShareAyahSheet(
                                    surahNumber: target.surahNumber,
                                    surahName: target.surahName,
                                    ayahNumber: target.ayah.number,
                                    ayahText: target.ayah.text,
                                    pageNumber: target.pageNumber,
                                    anchorPosition: target.globalTapPosition,
                                  );
                                },
                              ),

                            // مؤشر بصري أنيق يظهر لحظياً عند تغيير حجم الخط أو تنفيذ إجراء على الآية
                            IgnorePointer(
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 200),
                                opacity: _statusHudText != null ? 1.0 : 0.0,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 18),
                                  child: _StatusHudBadge(
                                    text: _statusHudText ?? '',
                                    icon: _statusHudIcon,
                                  ),
                                ),
                              ),
                            ),

                            // كبسولة التلاوة المصغرة في وضع ملء الشاشة (أسفل يمين الشاشة)
                            if (immersive && audioController.hasActiveSession)
                              Positioned(
                                bottom: 14,
                                right: 14,
                                child: ImmersiveAudioFloatingPill(
                                  audioController: audioController,
                                ),
                              ),

                            // زر عائم لإغلاق وضع ملء الشاشة (القراءة الغامرة) في أسفل يسار الشاشة
                            if (immersive)
                              Positioned(
                                bottom: 14,
                                left: 14,
                                child: Tooltip(
                                  message: 'إنهاء ملء الشاشة',
                                  child: Material(
                                    color: context.colors.cardBg.withValues(
                                      alpha: 0.90,
                                    ),
                                    shape: const CircleBorder(),
                                    elevation: 3,
                                    child: InkWell(
                                      key: const ValueKey(
                                        'exit_fullscreen_btn',
                                      ),
                                      customBorder: const CircleBorder(),
                                      onTap: () => responsiveController
                                          .setImmersiveReading(false),
                                      child: Container(
                                        padding: const EdgeInsets.all(9),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: context.colors.cardBorder,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.fullscreen_exit_rounded,
                                          size: 22,
                                          color: context.colors.navActive,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                            // زر عائم لإظهار شريط الأدوات السفلي عند إخفائه يدوياً في أسفل يسار الشاشة
                            if (!immersive && !showBottomBar)
                              Positioned(
                                bottom: 12,
                                left: 14,
                                child: Tooltip(
                                  message: 'إظهار شريط الأدوات',
                                  child: Material(
                                    color: context.colors.cardBg.withValues(
                                      alpha: 0.90,
                                    ),
                                    shape: const StadiumBorder(),
                                    elevation: 3,
                                    child: InkWell(
                                      key: const ValueKey(
                                        'show_reader_bar_btn',
                                      ),
                                      customBorder: const StadiumBorder(),
                                      onTap: () => responsiveController
                                          .setShowReaderBottomBar(true),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: ShapeDecoration(
                                          shape: StadiumBorder(
                                            side: BorderSide(
                                              color: context.colors.cardBorder,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.keyboard_arrow_up_rounded,
                                              size: 20,
                                              color: context.colors.navActive,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'الأدوات',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    context.colors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),

                  // 2. مشغل التلاوة المصغر (يظهر أعلى شريط التحكم عند وجود تلاوة نشطة)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => SizeTransition(
                      sizeFactor: animation,
                      axisAlignment: 1.0,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: !immersive && audioController.hasActiveSession
                        ? QuranAudioMiniPlayer(
                            audioController: audioController,
                            isPlayingOnOtherPage: isPlayingOnOtherPage,
                            currentViewPlayLabel: currentViewPlayLabel,
                            onPlayCurrentView: () {
                              _clearSelectedAyah();
                              unawaited(_playCurrentView(currentPage));
                            },
                            onEnqueueCurrentView: () {
                              _clearSelectedAyah();
                              final targetSurah =
                                  widget
                                      .readerController
                                      .preferredPlaySurahNumber ??
                                  currentPageData.primarySurahNumber;
                              final surahMeta = SurahIndexData
                                  .allSurahs[(targetSurah - 1).clamp(0, 113)];
                              audioController.addSurahToPlaylist(targetSurah);
                              _showStatusHud(
                                'تمت إضافة ${surahMeta.fullNameAr} إلى قائمة التشغيل',
                                icon: Icons.playlist_add_check_rounded,
                              );
                            },
                            onOpenPlaylistSheet: () => showAudioPlaylistSheet(
                              context,
                              currentSurahNumber:
                                  currentPageData.primarySurahNumber,
                            ),
                            onJumpToPlayingPage: playingAyah != null
                                ? () {
                                    _clearSelectedAyah();
                                    widget.readerController.goToPage(
                                      playingAyah.pageNumber,
                                    );
                                  }
                                : null,
                            onOpenReciterPicker: () => showReciterPickerSheet(
                              context,
                              currentPage: currentPage,
                              currentSurahNumber:
                                  currentPageData.primarySurahNumber,
                            ),
                            onOpenRepeatSheet: () => showHifzRepeatSheet(
                              context,
                              currentPage: currentPage,
                            ),
                            onOpenSleepTimerSheet: () =>
                                showSleepTimerSheet(context),
                            onOpenDownloadsSheet: () => showAudioDownloadsSheet(
                              context,
                              currentSurahNumber:
                                  currentPageData.primarySurahNumber,
                              currentPage: currentPage,
                            ),
                            onOpenTafsir: () => _openTafsirForCurrentContext(
                              context,
                              currentPage,
                            ),
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('hidden_audio_mini_player'),
                          ),
                  ),

                  // 3. الشريط السفلي الموحّد: السورة + تنقل الصفحات + الخط + الأدوات والثيمات
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => SizeTransition(
                      sizeFactor: animation,
                      axisAlignment: -1.0,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: showBottomBar
                        ? _ReaderBottomControls(
                            key: const ValueKey('reader_bottom_controls'),
                            surahName: currentPageData.headerSurahsLabel,
                            pageRangeLabel: pageRangeLabel,
                            currentPage: currentPage,
                            totalPages: SampleMushafRepository.totalMushafPages,
                            fontController: fontController,
                            themeController: themeController,
                            onFontChanged: _triggerFontHud,
                            onOpenSurahPicker: () {
                              _clearSelectedAyah();
                              showQuickSurahIndexModal(
                                context: context,
                                currentPage: currentPage,
                                onSelectPage: widget.readerController.goToPage,
                                onSelectSurah: _handleSelectSurahFromModal,
                                onSelectJuz: _handleSelectJuzFromModal,
                                onSelectAyah: _handleSelectSearchAyah,
                              );
                            },
                            onOpenSearch: () => _openQuranSearch(
                              context,
                              currentPageData.primarySurahNumber,
                            ),
                            onOpenTafsir: () => _openTafsirForCurrentContext(
                              context,
                              currentPage,
                            ),
                            onToggleImmersive: () {
                              _clearSelectedAyah();
                              responsiveController.toggleImmersiveReading();
                            },
                            onTogglePlayAudio: () {
                              _clearSelectedAyah();
                              if (!audioController.hasActiveSession ||
                                  isPlayingOnOtherPage) {
                                // إن كان المستخدم في سورة أو صفحة أخرى غير التلاوة الجارية:
                                // الضغط على تشغيل يشغل السورة/الصفحة الحالية مباشرة مكان التلاوة السابقة
                                unawaited(_playCurrentView(currentPage));
                              } else {
                                unawaited(
                                  audioController.togglePlayPause(
                                    fallbackPageNumber: currentPage,
                                  ),
                                );
                              }
                            },
                            onOpenReciterPicker: () {
                              _clearSelectedAyah();
                              showReciterPickerSheet(
                                context,
                                currentPage: currentPage,
                                currentSurahNumber:
                                    currentPageData.primarySurahNumber,
                              );
                            },
                            onOpenRepeatSheet: () {
                              _clearSelectedAyah();
                              showHifzRepeatSheet(
                                context,
                                currentPage: currentPage,
                              );
                            },
                            onOpenSleepTimerSheet: () {
                              _clearSelectedAyah();
                              showSleepTimerSheet(context);
                            },
                            onOpenAudioDownloadsSheet: () {
                              _clearSelectedAyah();
                              showAudioDownloadsSheet(
                                context,
                                currentSurahNumber:
                                    currentPageData.primarySurahNumber,
                                currentPage: currentPage,
                              );
                            },
                            onOpenPlaylistSheet: () {
                              _clearSelectedAyah();
                              showAudioPlaylistSheet(
                                context,
                                currentSurahNumber:
                                    currentPageData.primarySurahNumber,
                              );
                            },
                            onShareCurrent: () {
                              _clearSelectedAyah();
                              _shareCurrentContext(currentPage);
                            },
                            isAudioPlaying: audioController.isPlaying,
                            isPlayingOnOtherPage: isPlayingOnOtherPage,
                            currentViewPlayLabel: currentViewPlayLabel,
                            onHideBar: () {
                              _clearSelectedAyah();
                              responsiveController.setShowReaderBottomBar(
                                false,
                              );
                            },
                            onPrevious: () {
                              _clearSelectedAyah();
                              _bookController.previous();
                            },
                            onNext: () {
                              _clearSelectedAyah();
                              _bookController.next();
                            },
                            onJumpToPage: (page) {
                              _clearSelectedAyah();
                              widget.readerController.goToPage(page);
                            },
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('hidden_bottom_bar'),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// كبسولة (+ / -) للتحكم المباشر في حجم الخط مع استجابة فورية لعجلة الماوس (Scroll)
class _FontPlusMinusPill extends StatelessWidget {
  const _FontPlusMinusPill({
    required this.fontController,
    required this.showPercentage,
    required this.onChanged,
  });

  final FontScaleController fontController;
  final bool showPercentage;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;

    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent && event.scrollDelta.dy != 0) {
          if (event.scrollDelta.dy < 0) {
            fontController.increase(0.05);
          } else {
            fontController.decrease(0.05);
          }
          onChanged();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: customColors.chipBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: customColors.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: 'تصغير الخط (-)',
              child: InkWell(
                key: const ValueKey('font_decrease_btn'),
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  fontController.decrease();
                  onChanged();
                },
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.remove_rounded,
                    size: 17,
                    color: customColors.navActive,
                  ),
                ),
              ),
            ),
            if (showPercentage)
              Tooltip(
                message:
                    'اختيار خط المصحف وإعدادات العرض (نقر مزدوج للإعادة ١٠٠٪)',
                child: GestureDetector(
                  onTap: () => showQuickDisplaySheet(context),
                  onDoubleTap: () {
                    fontController.reset();
                    onChanged();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '${toArabicDigits(fontController.percentage)}٪',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: customColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              )
            else
              Tooltip(
                message: 'اختيار خط المصحف وإعدادات العرض',
                child: GestureDetector(
                  onTap: () => showQuickDisplaySheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      Icons.format_size_rounded,
                      size: 15,
                      color: customColors.textSecondary,
                    ),
                  ),
                ),
              ),
            Tooltip(
              message: 'تكبير الخط (+)',
              child: InkWell(
                key: const ValueKey('font_increase_btn'),
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  fontController.increase();
                  onChanged();
                },
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.add_rounded,
                    size: 17,
                    color: customColors.navActive,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusHudBadge extends StatelessWidget {
  const _StatusHudBadge({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: customColors.cardElevatedBg.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: customColors.navActive.withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: customColors.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: customColors.navActive),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: customColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReaderBottomControls extends StatelessWidget {
  const _ReaderBottomControls({
    super.key,
    required this.surahName,
    required this.pageRangeLabel,
    required this.currentPage,
    required this.totalPages,
    required this.fontController,
    required this.themeController,
    required this.onFontChanged,
    required this.onOpenSurahPicker,
    required this.onOpenSearch,
    required this.onOpenTafsir,
    required this.onToggleImmersive,
    required this.onTogglePlayAudio,
    required this.onOpenReciterPicker,
    required this.onOpenRepeatSheet,
    required this.onOpenSleepTimerSheet,
    required this.onOpenAudioDownloadsSheet,
    required this.onOpenPlaylistSheet,
    required this.onShareCurrent,
    required this.isAudioPlaying,
    required this.isPlayingOnOtherPage,
    required this.currentViewPlayLabel,
    required this.onHideBar,
    required this.onPrevious,
    required this.onNext,
    required this.onJumpToPage,
  });

  final String surahName;
  final String pageRangeLabel;
  final int currentPage;
  final int totalPages;
  final FontScaleController fontController;
  final ThemeController themeController;
  final VoidCallback onFontChanged;
  final VoidCallback onOpenSurahPicker;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenTafsir;
  final VoidCallback onToggleImmersive;
  final VoidCallback onTogglePlayAudio;
  final VoidCallback onOpenReciterPicker;
  final VoidCallback onOpenRepeatSheet;
  final VoidCallback onOpenSleepTimerSheet;
  final VoidCallback onOpenAudioDownloadsSheet;
  final VoidCallback onOpenPlaylistSheet;
  final VoidCallback onShareCurrent;
  final bool isAudioPlaying;
  final bool isPlayingOnOtherPage;
  final String currentViewPlayLabel;
  final VoidCallback onHideBar;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<int> onJumpToPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final layout = ResponsiveScope.of(context);

    // مجموعات الأيقونات القابلة للتوسع لأعلى (بما فيها الثيمات الستة الموحدة دون تكرار)
    final actionGroups = <ExpandableActionGroup>[
      ExpandableActionGroup(
        id: 'study',
        icon: Icons.auto_stories_rounded,
        tooltip: 'أدوات التدبر والتفسير',
        subIcons: [
          SubActionIconItem(
            icon: Icons.menu_book_rounded,
            tooltip: 'التفسير',
            onTap: onOpenTafsir,
          ),
          const SubActionIconItem(
            icon: Icons.translate_rounded,
            tooltip: 'الترجمة',
          ),
          SubActionIconItem(
            icon: Icons.search_rounded,
            tooltip: 'بحث الآيات',
            onTap: onOpenSearch,
          ),
        ],
      ),
      ExpandableActionGroup(
        id: 'audio',
        icon: isAudioPlaying
            ? Icons.graphic_eq_rounded
            : Icons.headphones_rounded,
        tooltip: 'التلاوة الصوتية',
        subIcons: [
          SubActionIconItem(
            icon: (isAudioPlaying && !isPlayingOnOtherPage)
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            tooltip: isPlayingOnOtherPage
                ? currentViewPlayLabel
                : (isAudioPlaying ? 'إيقاف مؤقت' : 'تشغيل التلاوة'),
            onTap: onTogglePlayAudio,
          ),
          SubActionIconItem(
            icon: Icons.record_voice_over_rounded,
            tooltip: 'القارئ والسرعة',
            onTap: onOpenReciterPicker,
          ),
          SubActionIconItem(
            icon: Icons.queue_music_rounded,
            tooltip: 'قائمة التشغيل',
            onTap: onOpenPlaylistSheet,
          ),
          SubActionIconItem(
            icon: Icons.repeat_rounded,
            tooltip: 'تكرار الحفظ',
            onTap: onOpenRepeatSheet,
          ),
          SubActionIconItem(
            icon: Icons.bedtime_rounded,
            tooltip: 'مؤقت الإيقاف',
            onTap: onOpenSleepTimerSheet,
          ),
          SubActionIconItem(
            icon: Icons.download_for_offline_rounded,
            tooltip: 'تحميل السور أوفلاين',
            onTap: onOpenAudioDownloadsSheet,
          ),
        ],
      ),
      ExpandableActionGroup(
        id: 'bookmarks',
        icon: Icons.bookmark_border_rounded,
        tooltip: 'العلامات والمشاركة',
        subIcons: [
          const SubActionIconItem(
            icon: Icons.bookmark_add_rounded,
            tooltip: 'حفظ علامة',
          ),
          const SubActionIconItem(
            icon: Icons.collections_bookmark_rounded,
            tooltip: 'الختمة',
          ),
          SubActionIconItem(
            icon: Icons.share_rounded,
            tooltip: 'مشاركة',
            onTap: onShareCurrent,
          ),
        ],
      ),
      ExpandableActionGroup(
        id: 'themes',
        icon: themeController.mode.icon,
        tooltip: 'الثيمات والمظهر',
        subIcons: [
          for (final mode in AppThemeMode.values)
            SubActionIconItem(
              icon: mode.icon,
              tooltip: 'ثيم ${mode.labelAr}',
              onTap: () => themeController.setMode(mode),
            ),
        ],
      ),
    ];

    final surahPicker = InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onOpenSurahPicker,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          children: [
            Icon(Icons.menu_book_rounded, color: colorScheme.primary, size: 20),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          surahName,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 17,
                        color: colorScheme.primary,
                      ),
                    ],
                  ),
                  Text(
                    '$pageRangeLabel • ${layout.mushafSpreadMode.labelAr}',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final sliderRow = Row(
      children: [
        IconButton(
          tooltip: 'الصفحة السابقة (→)',
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          onPressed: currentPage > 1 ? onPrevious : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: currentPage.toDouble(),
              min: 1,
              max: totalPages.toDouble(),
              divisions: totalPages - 1,
              label: 'صفحة ${toArabicDigits(currentPage)}',
              onChanged: (value) => onJumpToPage(value.round()),
            ),
          ),
        ),
        IconButton(
          tooltip: 'الصفحة التالية (←)',
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          onPressed: currentPage < totalPages ? onNext : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );

    final searchBtn = IconButton(
      key: const ValueKey('reader_search_btn'),
      tooltip: 'البحث في المصحف بالكلمة (Ctrl+F)',
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      padding: EdgeInsets.zero,
      onPressed: onOpenSearch,
      icon: const Icon(Icons.search_rounded, size: 20),
    );

    final tuneBtn = IconButton(
      tooltip: 'إعدادات العرض ومحاكي الشاشات',
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      padding: EdgeInsets.zero,
      onPressed: () => showQuickDisplaySheet(context),
      icon: const Icon(Icons.tune_rounded, size: 20),
    );

    final fullscreenBtn = IconButton(
      tooltip: 'وضع القراءة الغامرة',
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      padding: EdgeInsets.zero,
      onPressed: onToggleImmersive,
      icon: const Icon(Icons.fullscreen_rounded, size: 20),
    );

    final hideBarBtn = IconButton(
      key: const ValueKey('hide_reader_bar_btn'),
      tooltip: 'إخفاء شريط الأدوات',
      constraints: const BoxConstraints.tightFor(width: 30, height: 32),
      padding: EdgeInsets.zero,
      onPressed: onHideBar,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
    );

    return Container(
      margin: EdgeInsets.fromLTRB(
        layout.horizontalPadding * 0.65,
        2,
        layout.horizontalPadding * 0.65,
        8,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;

          if (availableWidth >= 700) {
            return Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: availableWidth >= 900 ? 220 : 155,
                  ),
                  child: surahPicker,
                ),
                const SizedBox(width: 4),
                const SizedBox(height: 22, child: VerticalDivider(width: 1)),
                const SizedBox(width: 4),
                Expanded(child: sliderRow),
                const SizedBox(width: 4),
                const SizedBox(height: 22, child: VerticalDivider(width: 1)),
                const SizedBox(width: 6),
                _FontPlusMinusPill(
                  fontController: fontController,
                  showPercentage: availableWidth >= 820,
                  onChanged: onFontChanged,
                ),
                const SizedBox(width: 4),
                AnchoredSubIconsBar(groups: actionGroups),
                searchBtn,
                tuneBtn,
                fullscreenBtn,
                hideBarBtn,
              ],
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: surahPicker),
                  const SizedBox(width: 4),
                  _FontPlusMinusPill(
                    fontController: fontController,
                    showPercentage: availableWidth >= 460,
                    onChanged: onFontChanged,
                  ),
                  const SizedBox(width: 2),
                  searchBtn,
                  tuneBtn,
                  fullscreenBtn,
                  hideBarBtn,
                ],
              ),
              Divider(
                height: 6,
                thickness: 0.7,
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
              Row(
                children: [
                  Expanded(child: sliderRow),
                  const SizedBox(width: 4),
                  const SizedBox(height: 22, child: VerticalDivider(width: 1)),
                  const SizedBox(width: 4),
                  AnchoredSubIconsBar(groups: actionGroups),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
