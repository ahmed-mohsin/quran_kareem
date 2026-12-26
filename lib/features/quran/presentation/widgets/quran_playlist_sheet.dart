import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../audio/quran_audio_controller.dart';
import '../../audio/quran_audio_models.dart';
import '../../audio/quran_reciter.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';

/// نافذة متجاوبة (Dialog على الشاشات العريضة / BottomSheet على الموبايل)
Future<void> _showResponsivePlaylistModal({
  required BuildContext context,
  required Widget child,
  double maxDialogWidth = 680,
  double maxDialogHeight = 680,
  double sheetHeightFactor = 0.88,
}) {
  final screenSize = MediaQuery.sizeOf(context);
  if (screenSize.width >= 640) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final mediaSize = MediaQuery.sizeOf(dialogContext);
        final w = math.min(mediaSize.width * 0.90, maxDialogWidth);
        final h = math.min(mediaSize.height * 0.88, maxDialogHeight);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: SizedBox(width: w, height: h, child: child),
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
        heightFactor: sheetHeightFactor,
        child: child,
      );
    },
  );
}

// =============================================================================
// 1. نافذة الاختيار عند الضغط على "قراءة" لآية في سورة أخرى أثناء وجود تلاوة نشطة
// =============================================================================

Future<void> showAyahPlayChoiceSheet(
  BuildContext context, {
  required int surahNumber,
  required String surahName,
  required int ayahNumber,
  VoidCallback? onPlayedNow,
  VoidCallback? onAddedToPlaylist,
  VoidCallback? onOpenPlaylist,
}) {
  final audio = QuranAudioController.instance;
  final currentAyah = audio.currentAyah;
  final currentSurahName = currentAyah?.surahName ?? 'التلاوة الحالية';

  final content = SafeArea(
    key: const ValueKey('play_or_enqueue_sheet'),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Builder(
              builder: (ctx) {
                final customColors = ctx.colors;
                final theme = Theme.of(ctx);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: customColors.navActive.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.queue_music_rounded,
                            color: customColors.navActive,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$surahName • آية ${toArabicDigits(ayahNumber)}',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'يعمل حالياً: $currentSurahName',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: customColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _PlayChoiceCard(
                      buttonKey: const ValueKey('play_choice_now_btn'),
                      icon: Icons.play_arrow_rounded,
                      accentColor: customColors.navActive,
                      title: 'تشغيل الآن',
                      subtitle:
                          'إيقاف التلاوة الحالية وتشغيل $surahName من آية ${toArabicDigits(ayahNumber)} فوراً',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        unawaited(
                          audio.playAyah(
                            surahNumber: surahNumber,
                            ayahNumber: ayahNumber,
                          ),
                        );
                        onPlayedNow?.call();
                      },
                    ),
                    const SizedBox(height: 10),
                    _PlayChoiceCard(
                      buttonKey: const ValueKey('play_choice_playlist_btn'),
                      icon: Icons.playlist_add_rounded,
                      accentColor: MushafThemeColors.of(ctx).ornamentGold,
                      title: 'إضافة إلى قائمة التشغيل',
                      subtitle: audio.isPlaylistMode
                          ? 'تُضاف $surahName إلى نهاية قائمة التشغيل الحالية'
                          : 'تستمر $currentSurahName ثم تبدأ $surahName بعدها تلقائياً',
                      onTap: () {
                        audio.addSurahToPlaylist(surahNumber);
                        Navigator.of(ctx).pop();
                        onAddedToPlaylist?.call();
                      },
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton.icon(
                        key: const ValueKey('play_choice_open_playlist_btn'),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          if (onOpenPlaylist != null) {
                            onOpenPlaylist();
                          } else {
                            unawaited(
                              showAudioPlaylistSheet(
                                context,
                                currentSurahNumber: surahNumber,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.queue_music_rounded, size: 18),
                        label: Text(
                          audio.playlist.isEmpty
                              ? 'فتح قائمة التشغيل'
                              : 'فتح قائمة التشغيل (${toArabicDigits(audio.playlist.length)})',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );

  final screenSize = MediaQuery.sizeOf(context);
  if (screenSize.width >= 640) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: content,
        ),
      ),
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
    builder: (_) => content,
  );
}

class _PlayChoiceCard extends StatelessWidget {
  const _PlayChoiceCard({
    required this.buttonKey,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    return Material(
      color: customColors.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accentColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accentColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: customColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: customColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_left_rounded,
                color: customColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 2. نافذة قائمة التشغيل (تكرار مستقل لكل سورة + قارئ مخصص لكل سورة + إعادة ترتيب)
// =============================================================================

Future<void> showAudioPlaylistSheet(
  BuildContext context, {
  int? currentSurahNumber,
}) {
  return _showResponsivePlaylistModal(
    context: context,
    child: _AudioPlaylistSheetBody(currentSurahNumber: currentSurahNumber),
  );
}

class _AudioPlaylistSheetBody extends StatelessWidget {
  const _AudioPlaylistSheetBody({this.currentSurahNumber});

  final int? currentSurahNumber;

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioController.instance;
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final theme = Theme.of(context);

    return ListenableBuilder(
      key: const ValueKey('audio_playlist_sheet'),
      listenable: audio,
      builder: (context, _) {
        final items = audio.playlist;
        final activeIndex = audio.activePlaylistIndex;
        final isPlaylistActive = audio.isPlaylistMode;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. الرأس: العنوان + عدد السور + تكرار القائمة + مسح + إغلاق
                Row(
                  children: [
                    Icon(
                      Icons.queue_music_rounded,
                      color: customColors.navActive,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'قائمة التشغيل',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: customColors.navActive.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${toArabicDigits(items.length)} سورة',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: customColors.navActive,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    IconButton(
                      key: const ValueKey('playlist_loop_btn'),
                      tooltip: audio.loopPlaylist
                          ? 'إلغاء تكرار القائمة'
                          : 'تكرار القائمة كاملة',
                      onPressed: () =>
                          audio.setLoopPlaylist(!audio.loopPlaylist),
                      style: audio.loopPlaylist
                          ? IconButton.styleFrom(
                              backgroundColor: mushafColors.ornamentGold
                                  .withValues(alpha: 0.18),
                              foregroundColor: mushafColors.ornamentGold,
                            )
                          : null,
                      icon: Icon(
                        Icons.repeat_rounded,
                        size: 20,
                        color: audio.loopPlaylist
                            ? mushafColors.ornamentGold
                            : customColors.textSecondary,
                      ),
                    ),
                    if (items.isNotEmpty)
                      IconButton(
                        key: const ValueKey('playlist_clear_btn'),
                        tooltip: 'مسح القائمة',
                        onPressed: audio.clearPlaylist,
                        icon: Icon(
                          Icons.delete_sweep_outlined,
                          size: 20,
                          color: customColors.textSecondary,
                        ),
                      ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),

                // توضيح القارئ الأساسي
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'القارئ الأساسي: ${audio.reciter.nameAr} — يمكنك تغيير القارئ والتكرار لكل سورة على حدة.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: customColors.textSecondary,
                    ),
                  ),
                ),

                // 2. شريط الإجراءات (تشغيل القائمة + إضافة سورة)
                if (items.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('playlist_play_toggle_btn'),
                        onPressed: () {
                          if (isPlaylistActive && audio.isActivelyPlaying) {
                            unawaited(audio.pause());
                          } else if (isPlaylistActive &&
                              !audio.isActivelyPlaying) {
                            unawaited(audio.resume());
                          } else {
                            unawaited(audio.playPlaylist(startIndex: 0));
                          }
                        },
                        icon: Icon(
                          isPlaylistActive && audio.isActivelyPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        label: Text(
                          isPlaylistActive && audio.isActivelyPlaying
                              ? 'إيقاف مؤقت'
                              : isPlaylistActive
                              ? 'استئناف'
                              : 'تشغيل القائمة',
                        ),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('playlist_add_surah_btn'),
                        onPressed: () => _showAddSurahPicker(context),
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('إضافة سورة'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],

                // 3. المحتوى: حالة فارغة أو قائمة قابلة لإعادة الترتيب
                Expanded(
                  child: items.isEmpty
                      ? _PlaylistEmptyState(
                          currentSurahNumber: currentSurahNumber,
                          onAddSurah: () => _showAddSurahPicker(context),
                          onAddCurrentSurah: currentSurahNumber == null
                              ? null
                              : () => audio.addSurahToPlaylist(
                                  currentSurahNumber!,
                                ),
                        )
                      : ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          itemCount: items.length,
                          onReorder: audio.reorderPlaylistItem,
                          proxyDecorator: (child, index, animation) {
                            return Material(
                              elevation: 6,
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              child: child,
                            );
                          },
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final isActive = activeIndex == index;
                            return Padding(
                              key: ValueKey('playlist_item_${item.id}'),
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _PlaylistItemCard(
                                index: index,
                                item: item,
                                isActive: isActive,
                                currentIteration: isActive
                                    ? audio.currentPlaylistItemIteration
                                    : 1,
                                defaultReciter: audio.reciter,
                                resolvedReciter: audio.reciterForPlaylistItem(
                                  item,
                                ),
                                onPlay: () =>
                                    unawaited(audio.playPlaylistItemAt(index)),
                                onRemove: () => unawaited(
                                  audio.removePlaylistItemAt(index),
                                ),
                                onDecrementRepeat: item.repeatCount > 1
                                    ? () => audio.updatePlaylistItemRepeatCount(
                                        index,
                                        item.repeatCount - 1,
                                      )
                                    : null,
                                onIncrementRepeat: item.repeatCount < 99
                                    ? () => audio.updatePlaylistItemRepeatCount(
                                        index,
                                        item.repeatCount + 1,
                                      )
                                    : null,
                                onPickReciter: () => _showItemReciterPicker(
                                  context,
                                  index: index,
                                  item: item,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlaylistEmptyState extends StatelessWidget {
  const _PlaylistEmptyState({
    required this.currentSurahNumber,
    required this.onAddSurah,
    required this.onAddCurrentSurah,
  });

  final int? currentSurahNumber;
  final VoidCallback onAddSurah;
  final VoidCallback? onAddCurrentSurah;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final theme = Theme.of(context);
    final currentSurahMeta =
        (currentSurahNumber != null &&
            currentSurahNumber! >= 1 &&
            currentSurahNumber! <= 114)
        ? SurahIndexData.allSurahs[currentSurahNumber! - 1]
        : null;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: customColors.navActive.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.queue_music_rounded,
                size: 32,
                color: customColors.navActive,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'قائمة التشغيل فارغة',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'أضف السور التي تريد الاستماع إليها بالتتابع، وحدّد عدد التكرارات والقارئ لكل سورة.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: customColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  key: const ValueKey('playlist_add_surah_btn'),
                  onPressed: onAddSurah,
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('إضافة سورة للقائمة'),
                ),
                if (currentSurahMeta != null && onAddCurrentSurah != null)
                  FilledButton.tonalIcon(
                    onPressed: onAddCurrentSurah,
                    icon: const Icon(Icons.playlist_add_rounded, size: 19),
                    label: Text('إضافة ${currentSurahMeta.fullNameAr}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistItemCard extends StatelessWidget {
  const _PlaylistItemCard({
    required this.index,
    required this.item,
    required this.isActive,
    required this.currentIteration,
    required this.defaultReciter,
    required this.resolvedReciter,
    required this.onPlay,
    required this.onRemove,
    required this.onDecrementRepeat,
    required this.onIncrementRepeat,
    required this.onPickReciter,
  });

  final int index;
  final QuranPlaylistItem item;
  final bool isActive;
  final int currentIteration;
  final QuranReciter defaultReciter;
  final QuranReciter resolvedReciter;
  final VoidCallback onPlay;
  final VoidCallback onRemove;
  final VoidCallback? onDecrementRepeat;
  final VoidCallback? onIncrementRepeat;
  final VoidCallback onPickReciter;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final surah = SurahIndexData.allSurahs[(item.surahNumber - 1).clamp(0, 113)];
    final isCustomReciter = item.reciterId != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 10),
      decoration: BoxDecoration(
        color: isActive
            ? customColors.navActive.withValues(alpha: 0.08)
            : customColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive
              ? customColors.navActive.withValues(alpha: 0.65)
              : customColors.cardBorder,
          width: isActive ? 1.3 : 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الصف العلوي: مقبض السحب + الرقم/مؤشر التشغيل + اسم السورة + زر الحذف
          Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    size: 20,
                    color: customColors.textSecondary,
                  ),
                ),
              ),
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isActive
                      ? customColors.navActive
                      : customColors.chipBg,
                  shape: BoxShape.circle,
                ),
                child: isActive
                    ? const Icon(
                        Icons.graphic_eq_rounded,
                        size: 16,
                        color: Colors.white,
                      )
                    : Text(
                        toArabicDigits(index + 1),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: customColors.textPrimary,
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onPlay,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          surah.fullNameAr,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: isActive
                                ? customColors.navActive
                                : customColors.textPrimary,
                          ),
                        ),
                        if (isActive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: customColors.navActive.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item.repeatCount > 1
                                  ? 'جارٍ التشغيل • دورة ${toArabicDigits(currentIteration)}/${toArabicDigits(item.repeatCount)}'
                                  : 'جارٍ التشغيل',
                              style: TextStyle(
                                fontSize: 10.5,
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
              IconButton(
                key: ValueKey('playlist_remove_$index'),
                tooltip: 'إزالة من القائمة',
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                padding: EdgeInsets.zero,
                onPressed: onRemove,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: customColors.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // الصف السفلي: عدّاد تكرار السورة + اختيار قارئ مخصص للسورة
          Padding(
            padding: const EdgeInsets.only(right: 28),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // عدّاد التكرار
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: customColors.chipBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: item.repeatCount > 1
                          ? mushafColors.ornamentGold.withValues(alpha: 0.55)
                          : customColors.cardBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        key: ValueKey('playlist_repeat_dec_$index'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: onDecrementRepeat,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.remove_rounded,
                            size: 16,
                            color: onDecrementRepeat == null
                                ? customColors.textSecondary.withValues(
                                    alpha: 0.35,
                                  )
                                : customColors.textPrimary,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          'تكرار ${toArabicDigits(item.repeatCount)}×',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: item.repeatCount > 1
                                ? mushafColors.ornamentGold
                                : customColors.textPrimary,
                          ),
                        ),
                      ),
                      InkWell(
                        key: ValueKey('playlist_repeat_inc_$index'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: onIncrementRepeat,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: onIncrementRepeat == null
                                ? customColors.textSecondary.withValues(
                                    alpha: 0.35,
                                  )
                                : customColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // زر اختيار قارئ مستقل للسورة
                InkWell(
                  key: ValueKey('playlist_reciter_btn_$index'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: onPickReciter,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isCustomReciter
                          ? customColors.navActive.withValues(alpha: 0.14)
                          : customColors.chipBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isCustomReciter
                            ? customColors.navActive.withValues(alpha: 0.55)
                            : customColors.cardBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.record_voice_over_rounded,
                          size: 15,
                          color: isCustomReciter
                              ? customColors.navActive
                              : customColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isCustomReciter
                                ? resolvedReciter.shortNameAr
                                : '${defaultReciter.shortNameAr} (الأساسي)',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isCustomReciter
                                  ? customColors.navActive
                                  : customColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: isCustomReciter
                              ? customColors.navActive
                              : customColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. منتقي القارئ الخاص بسورة داخل قائمة التشغيل
// =============================================================================

Future<void> _showItemReciterPicker(
  BuildContext context, {
  required int index,
  required QuranPlaylistItem item,
}) {
  return _showResponsivePlaylistModal(
    context: context,
    maxDialogWidth: 560,
    maxDialogHeight: 620,
    sheetHeightFactor: 0.82,
    child: _PlaylistItemReciterBody(index: index, item: item),
  );
}

class _PlaylistItemReciterBody extends StatefulWidget {
  const _PlaylistItemReciterBody({required this.index, required this.item});

  final int index;
  final QuranPlaylistItem item;

  @override
  State<_PlaylistItemReciterBody> createState() =>
      _PlaylistItemReciterBodyState();
}

class _PlaylistItemReciterBodyState extends State<_PlaylistItemReciterBody> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioController.instance;
    final customColors = context.colors;
    final theme = Theme.of(context);
    final surah =
        SurahIndexData.allSurahs[(widget.item.surahNumber - 1).clamp(0, 113)];
    final query = normalizeArabicForSearch(_searchController.text);
    final filtered = QuranReciters.all.where((r) {
      if (query.isEmpty) return true;
      return normalizeArabicForSearch(r.nameAr).contains(query) ||
          normalizeArabicForSearch(r.shortNameAr).contains(query) ||
          normalizeArabicForSearch(r.countryAr).contains(query);
    }).toList();
    final isUsingDefault = widget.item.reciterId == null;

    return SafeArea(
      key: const ValueKey('playlist_item_reciter_sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.record_voice_over_rounded,
                  color: customColors.navActive,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'قارئ ${surah.fullNameAr}',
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
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث عن قارئ...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                filled: true,
                fillColor: customColors.chipBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: customColors.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: customColors.cardBorder),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                children: [
                  // خيار القارئ الأساسي
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: isUsingDefault
                          ? customColors.navActive.withValues(alpha: 0.12)
                          : customColors.cardBg,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        key: const ValueKey('playlist_reciter_default_option'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          unawaited(
                            audio.updatePlaylistItemReciter(widget.index, null),
                          );
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isUsingDefault
                                  ? customColors.navActive
                                  : customColors.cardBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.star_outline_rounded,
                                color: customColors.navActive,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'القارئ الأساسي (${audio.reciter.nameAr})',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (isUsingDefault)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: customColors.navActive,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  for (final r in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Material(
                        color: (!isUsingDefault &&
                                widget.item.reciterId == r.id)
                            ? customColors.navActive.withValues(alpha: 0.12)
                            : customColors.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: ValueKey('playlist_reciter_option_${r.id}'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            unawaited(
                              audio.updatePlaylistItemReciter(
                                widget.index,
                                r.id,
                              ),
                            );
                            Navigator.of(context).pop();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: (!isUsingDefault &&
                                        widget.item.reciterId == r.id)
                                    ? customColors.navActive
                                    : customColors.cardBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        r.nameAr,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${r.style.labelAr} • ${r.countryAr}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: customColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!isUsingDefault &&
                                    widget.item.reciterId == r.id)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: customColors.navActive,
                                    size: 20,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 4. منتقي السورة لإضافتها إلى قائمة التشغيل
// =============================================================================

Future<void> _showAddSurahPicker(BuildContext context) {
  return _showResponsivePlaylistModal(
    context: context,
    maxDialogWidth: 560,
    maxDialogHeight: 620,
    sheetHeightFactor: 0.82,
    child: const _PlaylistAddSurahBody(),
  );
}

class _PlaylistAddSurahBody extends StatefulWidget {
  const _PlaylistAddSurahBody();

  @override
  State<_PlaylistAddSurahBody> createState() => _PlaylistAddSurahBodyState();
}

class _PlaylistAddSurahBodyState extends State<_PlaylistAddSurahBody> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioController.instance;
    final customColors = context.colors;
    final theme = Theme.of(context);
    final query = normalizeArabicForSearch(_searchController.text);
    final filtered = SurahIndexData.allSurahs.where((s) {
      if (query.isEmpty) return true;
      return normalizeArabicForSearch(s.nameAr).contains(query) ||
          normalizeArabicForSearch(s.fullNameAr).contains(query) ||
          s.number.toString() == query;
    }).toList();

    return SafeArea(
      key: const ValueKey('playlist_add_surah_sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.playlist_add_rounded,
                  color: customColors.navActive,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'إضافة سورة إلى القائمة',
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
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث باسم السورة أو رقمها...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                filled: true,
                fillColor: customColors.chipBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: customColors.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: customColors.cardBorder),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final surah = filtered[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: customColors.cardBg,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        key: ValueKey('playlist_add_surah_${surah.number}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          audio.addSurahToPlaylist(
                            surah.number,
                            seedCurrentIfActive: true,
                          );
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: customColors.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: customColors.chipBg,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  toArabicDigits(surah.number),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: customColors.navActive,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      surah.fullNameAr,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${surah.revelationPlace.labelAr} • ${toArabicDigits(surah.versesCount)} آية',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: customColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.add_circle_outline_rounded,
                                color: customColors.navActive,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
