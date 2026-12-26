import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../audio/audio_offline_manager.dart';
import '../../audio/quran_audio_controller.dart';
import '../../data/sample_mushaf_pages.dart';

/// شريط مشغل التلاوة المصغر (يظهر أعلى شريط التحكم السفلي أثناء تشغيل التلاوة)
class QuranAudioMiniPlayer extends StatelessWidget {
  const QuranAudioMiniPlayer({
    super.key,
    required this.audioController,
    required this.onOpenReciterPicker,
    required this.onOpenRepeatSheet,
    required this.onOpenSleepTimerSheet,
    required this.onOpenDownloadsSheet,
    this.onOpenPlaylistSheet,
    this.onEnqueueCurrentView,
    this.isPlayingOnOtherPage = false,
    this.currentViewPlayLabel,
    this.onPlayCurrentView,
    this.onJumpToPlayingPage,
    this.onOpenTafsir,
    this.onTapAyahInfo,
  });

  final QuranAudioController audioController;
  final VoidCallback onOpenReciterPicker;
  final VoidCallback onOpenRepeatSheet;
  final VoidCallback onOpenSleepTimerSheet;
  final VoidCallback onOpenDownloadsSheet;
  final VoidCallback? onOpenPlaylistSheet;
  final VoidCallback? onEnqueueCurrentView;
  final bool isPlayingOnOtherPage;
  final String? currentViewPlayLabel;
  final VoidCallback? onPlayCurrentView;
  final VoidCallback? onJumpToPlayingPage;
  final VoidCallback? onOpenTafsir;
  final VoidCallback? onTapAyahInfo;

  static const List<double> _speedCycle = <double>[0.75, 1.0, 1.25, 1.5];

  double _nextSpeed(double current) {
    for (final s in _speedCycle) {
      if (s > current + 0.05) return s;
    }
    return _speedCycle.first;
  }

  String _formatSpeedLabel(double speed) {
    if ((speed - 1.0).abs() < 0.02) return '١×';
    if ((speed - 0.75).abs() < 0.02) return '٠.٧٥×';
    if ((speed - 1.25).abs() < 0.02) return '١.٢٥×';
    if ((speed - 1.5).abs() < 0.02) return '١.٥×';
    final whole = speed.floor();
    final tenths = ((speed - whole) * 10).round();
    return '${toArabicDigits(whole)}.${toArabicDigits(tenths)}×';
  }

  @override
  Widget build(BuildContext context) {
    final currentAyah = audioController.currentAyah;
    if (currentAyah == null) return const SizedBox.shrink();

    final layout = ResponsiveScope.of(context);
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final reciter = audioController.activeReciter;
    final isPlayingBasmalah = audioController.isPlayingBasmalah;
    final activePlaylistItem = audioController.activePlaylistItem;
    final isPlaylistMode = audioController.isPlaylistMode;
    final isOfflineAyah = isPlayingBasmalah
        ? AudioOfflineManager.instance.isAyahDownloaded(reciter.id, 1, 1)
        : AudioOfflineManager.instance.isAyahDownloaded(
            reciter.id,
            currentAyah.surahNumber,
            currentAyah.ayah.number,
          );
    final repeatConfig = audioController.repeatConfig;
    final sleepTimer = audioController.sleepTimer;
    final durationMs = audioController.duration.inMilliseconds;
    final positionMs = audioController.position.inMilliseconds.clamp(
      0,
      durationMs > 0 ? durationMs : 1,
    );
    final progress = durationMs > 0 ? (positionMs / durationMs) : 0.0;

    return Container(
      key: const ValueKey('quran_audio_mini_player'),
      margin: EdgeInsets.fromLTRB(
        layout.horizontalPadding * 0.65,
        2,
        layout.horizontalPadding * 0.65,
        2,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: customColors.navActive.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: customColors.shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // شريط التقدم الرفيع في أعلى المشغل
          if (audioController.isLoading)
            LinearProgressIndicator(
              minHeight: 2.5,
              backgroundColor: customColors.divider.withValues(alpha: 0.4),
              color: customColors.navActive,
            )
          else
            LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 2.5,
              backgroundColor: customColors.divider.withValues(alpha: 0.35),
              color: customColors.navActive,
            ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 460;

                return Row(
                  children: [
                    // 1. أزرار التحكم الأساسية (السابقة / تشغيل-إيقاف / التالية)
                    if (!isCompact)
                      _MiniIconButton(
                        buttonKey: const ValueKey('audio_mini_prev_btn'),
                        tooltip: 'الآية السابقة',
                        icon: Icons.skip_previous_rounded,
                        color: customColors.textPrimary,
                        onTap: audioController.previousAyah,
                      ),
                    _MiniPlayPauseButton(
                      isPlaying: audioController.isPlaying,
                      isLoading: audioController.isLoading,
                      isPausedBetweenAyahs:
                          audioController.isPausedBetweenAyahs,
                      onTap: () => audioController.togglePlayPause(),
                    ),
                    _MiniIconButton(
                      buttonKey: const ValueKey('audio_mini_next_btn'),
                      tooltip: 'الآية التالية',
                      icon: Icons.skip_next_rounded,
                      color: customColors.textPrimary,
                      onTap: audioController.nextAyah,
                    ),

                    const SizedBox(width: 6),

                    // 2. معلومات الآية الحالية والقارئ + شارات التكرار والمؤقت
                    Expanded(
                      child: InkWell(
                        key: const ValueKey('audio_mini_reciter_btn'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: onTapAyahInfo ?? onOpenReciterPicker,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      isPlayingBasmalah
                                          ? '${currentAyah.surahName} • البسملة'
                                          : '${currentAyah.surahName} • آية ${toArabicDigits(currentAyah.ayah.number)}',
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: customColors.textPrimary,
                                          ),
                                    ),
                                  ),
                                  if (isOfflineAyah) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.offline_pin_rounded,
                                      size: 13,
                                      color: customColors.navActive,
                                    ),
                                  ],
                                ],
                              ),
                              Wrap(
                                spacing: 4,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    reciter.shortNameAr,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: customColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (isPlaylistMode) ...[
                                    _MiniBadge(
                                      label: isCompact
                                          ? '${toArabicDigits(audioController.activePlaylistIndex! + 1)}/${toArabicDigits(audioController.playlist.length)}'
                                          : 'القائمة ${toArabicDigits(audioController.activePlaylistIndex! + 1)}/${toArabicDigits(audioController.playlist.length)}',
                                      icon: Icons.queue_music_rounded,
                                      color: customColors.navActive,
                                    ),
                                    if (activePlaylistItem != null &&
                                        activePlaylistItem.repeatCount > 1)
                                      _MiniBadge(
                                        label:
                                            '${toArabicDigits(audioController.currentPlaylistItemIteration)}/${toArabicDigits(activePlaylistItem.repeatCount)}×',
                                        color: mushafColors.ornamentGold,
                                      ),
                                  ],
                                  if (repeatConfig.isActive)
                                    _MiniBadge(
                                      label: repeatConfig.summaryBadgeAr,
                                      color: mushafColors.ornamentGold,
                                    ),
                                  if (sleepTimer.isActive)
                                    _MiniBadge(
                                      label: sleepTimer.shortLabelAr,
                                      icon: Icons.bedtime_rounded,
                                      color: customColors.navActive,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 4),

                    // 3. سرعة التلاوة
                    Tooltip(
                      message: 'تغيير سرعة التلاوة',
                      child: InkWell(
                        key: const ValueKey('audio_mini_speed_btn'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => audioController.setPlaybackSpeed(
                          _nextSpeed(audioController.playbackSpeed),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (audioController.playbackSpeed - 1.0).abs() >
                                    0.02
                                ? customColors.navActive.withValues(alpha: 0.14)
                                : customColors.chipBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: customColors.cardBorder),
                          ),
                          child: Text(
                            _formatSpeedLabel(audioController.playbackSpeed),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color:
                                  (audioController.playbackSpeed - 1.0).abs() >
                                      0.02
                                  ? customColors.navActive
                                  : customColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 2),

                    // 4. قائمة التشغيل
                    if (onOpenPlaylistSheet != null)
                      _MiniIconButton(
                        buttonKey: const ValueKey('audio_mini_playlist_btn'),
                        tooltip: 'قائمة التشغيل',
                        icon: Icons.queue_music_rounded,
                        active:
                            isPlaylistMode || audioController.playlist.isNotEmpty,
                        color: (isPlaylistMode ||
                                audioController.playlist.isNotEmpty)
                            ? customColors.navActive
                            : customColors.textSecondary,
                        onTap: onOpenPlaylistSheet!,
                      ),

                    // 5. تكرار الحفظ
                    _MiniIconButton(
                      buttonKey: const ValueKey('audio_mini_repeat_btn'),
                      tooltip: 'تكرار الحفظ',
                      icon: Icons.repeat_rounded,
                      active: repeatConfig.isActive,
                      color: repeatConfig.isActive
                          ? mushafColors.ornamentGold
                          : customColors.textSecondary,
                      onTap: onOpenRepeatSheet,
                    ),

                    // 5. مؤقت الإيقاف
                    _MiniIconButton(
                      buttonKey: const ValueKey('audio_mini_timer_btn'),
                      tooltip: 'مؤقت الإيقاف',
                      icon: Icons.timer_outlined,
                      active: sleepTimer.isActive,
                      color: sleepTimer.isActive
                          ? customColors.navActive
                          : customColors.textSecondary,
                      onTap: onOpenSleepTimerSheet,
                    ),

                    // 6. التحميل أوفلاين وتفسير الآية الحالية (في الشاشات المتوسطة والكبيرة)
                    if (!isCompact && onOpenTafsir != null)
                      _MiniIconButton(
                        buttonKey: const ValueKey('audio_mini_tafsir_btn'),
                        tooltip: 'تفسير الآية الحالية',
                        icon: Icons.menu_book_outlined,
                        color: customColors.textSecondary,
                        onTap: onOpenTafsir!,
                      ),

                    if (!isCompact)
                      _MiniIconButton(
                        buttonKey: const ValueKey('audio_mini_downloads_btn'),
                        tooltip: 'تحميل السور أوفلاين',
                        icon: Icons.download_for_offline_outlined,
                        color: customColors.textSecondary,
                        onTap: onOpenDownloadsSheet,
                      ),

                    // 7. إغلاق المشغل
                    _MiniIconButton(
                      buttonKey: const ValueKey('audio_mini_stop_btn'),
                      tooltip: 'إيقاف وإغلاق المشغل',
                      icon: Icons.close_rounded,
                      color: customColors.textSecondary,
                      onTap: audioController.stop,
                    ),
                  ],
                );
              },
            ),
          ),

          // شريط سياقي يظهر فقط عند تصفح سورة/صفحة أخرى أثناء استمرار التلاوة:
          // يتيح تشغيل السورة الحالية فوراً مكان التلاوة الجارية أو الرجوع لصفحة التلاوة
          if (isPlayingOnOtherPage && onPlayCurrentView != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: customColors.pillBg.withValues(alpha: 0.85),
                border: Border(
                  top: BorderSide(
                    color: customColors.divider.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('audio_mini_play_current_btn'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: onPlayCurrentView,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_circle_filled_rounded,
                              size: 18,
                              color: customColors.navActive,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                currentViewPlayLabel ?? 'تشغيل الصفحة الحالية',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: customColors.navActive,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (onEnqueueCurrentView != null) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      key: const ValueKey('audio_mini_enqueue_current_btn'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: onEnqueueCurrentView,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          '+ للقائمة',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: mushafColors.ornamentGold,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (onJumpToPlayingPage != null) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      key: const ValueKey('audio_mini_jump_playing_btn'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: onJumpToPlayingPage,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          'صفحة التلاوة',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: customColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

          // رسالة الخطأ عند تعذر التحميل مع زر إعادة المحاولة
          if (audioController.errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              color: colorScheme.errorContainer.withValues(alpha: 0.7),
              child: Row(
                children: [
                  Icon(
                    Icons.wifi_off_rounded,
                    size: 15,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      audioController.errorMessage!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: audioController.resume,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// كبسولة صوتية عائمة مصغرة تظهر في وضع القراءة الغامرة (ملء الشاشة)
class ImmersiveAudioFloatingPill extends StatelessWidget {
  const ImmersiveAudioFloatingPill({super.key, required this.audioController});

  final QuranAudioController audioController;

  @override
  Widget build(BuildContext context) {
    final currentAyah = audioController.currentAyah;
    if (currentAyah == null) return const SizedBox.shrink();
    final customColors = context.colors;

    return Material(
      key: const ValueKey('immersive_audio_pill'),
      color: customColors.cardBg.withValues(alpha: 0.92),
      shape: const StadiumBorder(),
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(
              color: customColors.navActive.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => audioController.togglePlayPause(),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  audioController.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 20,
                  color: customColors.navActive,
                ),
              ),
            ),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 165),
              child: Text(
                audioController.isPlayingBasmalah
                    ? '${currentAyah.surahName} (البسملة)'
                    : '${currentAyah.surahName} (${toArabicDigits(currentAyah.ayah.number)})',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: customColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: audioController.stop,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: customColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPlayPauseButton extends StatelessWidget {
  const _MiniPlayPauseButton({
    required this.isPlaying,
    required this.isLoading,
    required this.isPausedBetweenAyahs,
    required this.onTap,
  });

  final bool isPlaying;
  final bool isLoading;
  final bool isPausedBetweenAyahs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;

    return Tooltip(
      message: isPlaying ? 'إيقاف مؤقت' : 'استئناف التلاوة',
      child: Material(
        color: customColors.navActive,
        shape: const CircleBorder(),
        child: InkWell(
          key: const ValueKey('audio_mini_play_pause_btn'),
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: isLoading
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    isPausedBetweenAyahs
                        ? Icons.hourglass_top_rounded
                        : isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
          ),
        ),
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
    this.active = false,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: active
              ? BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                )
              : null,
          alignment: Alignment.center,
          child: Icon(icon, size: 19, color: color),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
