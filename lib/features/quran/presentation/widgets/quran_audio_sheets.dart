import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../audio/audio_offline_manager.dart';
import '../../audio/quran_audio_controller.dart';
import '../../audio/quran_audio_models.dart';
import '../../audio/quran_reciter.dart';
import '../../data/quran_repository.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';

/// دالة مساعدة موحدة لعرض نافذة متجاوبة (Dialog على الشاشات العريضة / BottomSheet على الموبايل)
Future<void> _showResponsiveAudioModal({
  required BuildContext context,
  required Widget child,
  double maxDialogWidth = 680,
  double maxDialogHeight = 680,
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
      return FractionallySizedBox(heightFactor: 0.88, child: child);
    },
  );
}

// =============================================================================
// 1. نافذة اختيار القارئ وإعدادات التلاوة (السرعة + تقليب الصفحات التلقائي)
// =============================================================================

Future<void> showReciterPickerSheet(
  BuildContext context, {
  required int currentPage,
  required int currentSurahNumber,
}) {
  return _showResponsiveAudioModal(
    context: context,
    child: _ReciterPickerBody(
      currentPage: currentPage,
      currentSurahNumber: currentSurahNumber,
    ),
  );
}

class _ReciterPickerBody extends StatefulWidget {
  const _ReciterPickerBody({
    required this.currentPage,
    required this.currentSurahNumber,
  });

  final int currentPage;
  final int currentSurahNumber;

  @override
  State<_ReciterPickerBody> createState() => _ReciterPickerBodyState();
}

class _ReciterPickerBodyState extends State<_ReciterPickerBody> {
  final TextEditingController _searchController = TextEditingController();
  ReciterStyle? _styleFilter;

  static const List<double> _speedOptions = <double>[
    0.75,
    0.85,
    1.0,
    1.15,
    1.25,
    1.5,
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final theme = Theme.of(context);
    final audio = QuranAudioController.instance;
    final offline = AudioOfflineManager.instance;

    return ListenableBuilder(
      key: const ValueKey('reciter_picker_sheet'),
      listenable: Listenable.merge([audio, offline]),
      builder: (context, _) {
        final query = normalizeArabicForSearch(_searchController.text);
        final filtered = QuranReciters.all.where((r) {
          if (_styleFilter != null && r.style != _styleFilter) return false;
          if (query.isEmpty) return true;
          return normalizeArabicForSearch(r.nameAr).contains(query) ||
              normalizeArabicForSearch(r.shortNameAr).contains(query) ||
              normalizeArabicForSearch(r.countryAr).contains(query);
        }).toList();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // العنوان وزر التحميلات
                Row(
                  children: [
                    Icon(
                      Icons.record_voice_over_rounded,
                      color: customColors.navActive,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'القارئ وإعدادات التلاوة',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        showAudioDownloadsSheet(
                          context,
                          currentSurahNumber: widget.currentSurahNumber,
                          currentPage: widget.currentPage,
                        );
                      },
                      icon: const Icon(
                        Icons.download_for_offline_rounded,
                        size: 18,
                      ),
                      label: const Text('أوفلاين'),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // سرعة التلاوة وتقليب الصفحات التلقائي
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: customColors.cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: customColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'سرعة التلاوة',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: customColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final speed in _speedOptions)
                            ChoiceChip(
                              label: Text(_formatSpeed(speed)),
                              selected:
                                  (audio.playbackSpeed - speed).abs() < 0.02,
                              onSelected: (_) => audio.setPlaybackSpeed(speed),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'تقليب صفحات المصحف تلقائياً مع التلاوة',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: audio.autoFlipPage,
                        onChanged: audio.setAutoFlipPage,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // البحث وتصفية نوع القراءة
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم القارئ...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.clear_rounded, size: 18),
                          )
                        : null,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('الكل'),
                        selected: _styleFilter == null,
                        onSelected: (_) => setState(() => _styleFilter = null),
                      ),
                      const SizedBox(width: 6),
                      for (final style in ReciterStyle.values) ...[
                        FilterChip(
                          label: Text(style.labelAr),
                          selected: _styleFilter == style,
                          onSelected: (_) => setState(
                            () => _styleFilter = _styleFilter == style
                                ? null
                                : style,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // قائمة القراء
                Expanded(
                  child: ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final reciter = filtered[index];
                      final selected = audio.reciter.id == reciter.id;
                      final downloadedSurahs = offline.downloadedSurahsCount(
                        reciter.id,
                      );

                      return InkWell(
                        key: ValueKey('reciter_item_${reciter.id}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          unawaited(audio.setReciter(reciter));
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? customColors.navActive.withValues(alpha: 0.10)
                                : customColors.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? customColors.navActive
                                  : customColors.cardBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: selected
                                    ? customColors.navActive
                                    : customColors.chipBg,
                                child: Icon(
                                  Icons.mic_rounded,
                                  size: 18,
                                  color: selected
                                      ? Colors.white
                                      : customColors.navActive,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reciter.nameAr,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: customColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        _StyleTag(label: reciter.style.labelAr),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${reciter.countryAr} • ${toArabicDigits(reciter.bitrateKbps)} ك.ب/ث',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: customColors.textSecondary,
                                          ),
                                        ),
                                        if (downloadedSurahs > 0) ...[
                                          const SizedBox(width: 6),
                                          Text(
                                            '• ${toArabicDigits(downloadedSurahs)} سورة',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: customColors.navActive,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: customColors.navActive,
                                ),
                            ],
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

  static String _formatSpeed(double speed) {
    final s = speed.toString();
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    final converted = s.split('').map((c) {
      final d = int.tryParse(c);
      return d != null ? arabicDigits[d] : c;
    }).join();
    return '$converted×';
  }
}

class _StyleTag extends StatelessWidget {
  const _StyleTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: customColors.chipBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: customColors.cardBorder),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: customColors.navActive,
        ),
      ),
    );
  }
}

// =============================================================================
// 2. نافذة تكرار الحفظ والمراجعة
// =============================================================================

Future<void> showHifzRepeatSheet(
  BuildContext context, {
  required int currentPage,
}) {
  return _showResponsiveAudioModal(
    context: context,
    maxDialogWidth: 620,
    maxDialogHeight: 650,
    child: _HifzRepeatBody(currentPage: currentPage),
  );
}

class _HifzRepeatBody extends StatefulWidget {
  const _HifzRepeatBody({required this.currentPage});

  final int currentPage;

  @override
  State<_HifzRepeatBody> createState() => _HifzRepeatBodyState();
}

class _HifzRepeatBodyState extends State<_HifzRepeatBody> {
  late AudioRepeatScope _scope;
  late int _ayahRepeatCount;
  late int _rangeRepeatCount;
  late int _pauseSeconds;
  late int _startSurah;
  late int _startAyah;
  late int _endSurah;
  late int _endAyah;

  static const List<int> _countChoices = <int>[1, 2, 3, 5, 7, 10, 0];
  static const List<int> _pauseChoices = <int>[0, 1, 2, 3, 5];

  @override
  void initState() {
    super.initState();
    final current = QuranAudioController.instance.repeatConfig;
    _scope = current.scope;
    _ayahRepeatCount = current.ayahRepeatCount;
    _rangeRepeatCount = current.rangeRepeatCount;
    _pauseSeconds = current.pauseBetweenAyahsSeconds;

    final page = QuranRepository.instance.getPage(widget.currentPage);
    final firstSec = page.sections.first;
    final lastSec = page.sections.last;
    final defaultStart =
        current.rangeStart ??
        AyahRef(
          surahNumber: firstSec.surahNumber,
          ayahNumber: firstSec.verses.first.number,
        );
    final defaultEnd =
        current.rangeEnd ??
        AyahRef(
          surahNumber: lastSec.surahNumber,
          ayahNumber: lastSec.verses.last.number,
        );

    _startSurah = defaultStart.surahNumber;
    _startAyah = defaultStart.ayahNumber;
    _endSurah = defaultEnd.surahNumber;
    _endAyah = defaultEnd.ayahNumber;
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final theme = Theme.of(context);

    final startMaxAyahs = SurahIndexData.allSurahs[_startSurah - 1].versesCount;
    final endMaxAyahs = SurahIndexData.allSurahs[_endSurah - 1].versesCount;

    return SafeArea(
      key: const ValueKey('hifz_repeat_sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.repeat_rounded, color: mushafColors.ornamentGold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تكرار الحفظ والمراجعة',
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

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionTitle('نطاق التكرار'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final scope in AudioRepeatScope.values)
                          ChoiceChip(
                            key: ValueKey('hifz_scope_${scope.name}'),
                            label: Text(scope.labelAr),
                            selected: _scope == scope,
                            onSelected: (_) => setState(() => _scope = scope),
                          ),
                      ],
                    ),

                    if (_scope == AudioRepeatScope.customRange) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: customColors.cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: customColors.cardBorder),
                        ),
                        child: Column(
                          children: [
                            _AyahSelectorRow(
                              label: 'من:',
                              surahNumber: _startSurah,
                              ayahNumber: _startAyah.clamp(1, startMaxAyahs),
                              maxAyahs: startMaxAyahs,
                              onSurahChanged: (s) => setState(() {
                                _startSurah = s;
                                _startAyah = 1;
                                if (_endSurah < _startSurah) {
                                  _endSurah = _startSurah;
                                  _endAyah = SurahIndexData
                                      .allSurahs[_endSurah - 1]
                                      .versesCount;
                                }
                              }),
                              onAyahChanged: (a) =>
                                  setState(() => _startAyah = a),
                            ),
                            const SizedBox(height: 8),
                            _AyahSelectorRow(
                              label: 'إلى:',
                              surahNumber: _endSurah,
                              ayahNumber: _endAyah.clamp(1, endMaxAyahs),
                              maxAyahs: endMaxAyahs,
                              onSurahChanged: (s) => setState(() {
                                _endSurah = s;
                                _endAyah = SurahIndexData
                                    .allSurahs[_endSurah - 1]
                                    .versesCount;
                              }),
                              onAyahChanged: (a) =>
                                  setState(() => _endAyah = a),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),
                    _SectionTitle('تكرار الآية الواحدة'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in _countChoices)
                          ChoiceChip(
                            label: Text(
                              c == 0
                                  ? 'بلا نهاية (∞)'
                                  : '${toArabicDigits(c)}×',
                            ),
                            selected: _ayahRepeatCount == c,
                            onSelected: (_) =>
                                setState(() => _ayahRepeatCount = c),
                          ),
                      ],
                    ),

                    if (_scope != AudioRepeatScope.off &&
                        _scope != AudioRepeatScope.singleAyah) ...[
                      const SizedBox(height: 14),
                      _SectionTitle('تكرار المقطع بالكامل'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in _countChoices)
                            ChoiceChip(
                              label: Text(
                                c == 0
                                    ? 'بلا نهاية (∞)'
                                    : '${toArabicDigits(c)}×',
                              ),
                              selected: _rangeRepeatCount == c,
                              onSelected: (_) =>
                                  setState(() => _rangeRepeatCount = c),
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 14),
                    _SectionTitle('سكتة بعد كل آية للترديد'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final sec in _pauseChoices)
                          ChoiceChip(
                            label: Text(
                              sec == 0
                                  ? 'بدون سكتة'
                                  : '${toArabicDigits(sec)} ثوانٍ',
                            ),
                            selected: _pauseSeconds == sec,
                            onSelected: (_) =>
                                setState(() => _pauseSeconds = sec),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton(
                  key: const ValueKey('hifz_reset_btn'),
                  onPressed: () {
                    unawaited(
                      QuranAudioController.instance.applyRepeatConfig(
                        const HifzRepeatConfig.off(),
                      ),
                    );
                    Navigator.of(context).pop();
                  },
                  child: const Text('إيقاف التكرار'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('hifz_apply_btn'),
                    onPressed: () {
                      final config = HifzRepeatConfig(
                        scope: _scope,
                        ayahRepeatCount: _ayahRepeatCount,
                        rangeRepeatCount: _rangeRepeatCount,
                        rangeStart: _scope == AudioRepeatScope.customRange
                            ? AyahRef(
                                surahNumber: _startSurah,
                                ayahNumber: _startAyah,
                              )
                            : null,
                        rangeEnd: _scope == AudioRepeatScope.customRange
                            ? AyahRef(
                                surahNumber: _endSurah,
                                ayahNumber: _endAyah,
                              )
                            : null,
                        pauseBetweenAyahsSeconds: _pauseSeconds,
                      );
                      unawaited(
                        QuranAudioController.instance.applyRepeatConfig(
                          config,
                          startImmediately: true,
                          currentPage: widget.currentPage,
                        ),
                      );
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('تطبيق وتشغيل'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AyahSelectorRow extends StatelessWidget {
  const _AyahSelectorRow({
    required this.label,
    required this.surahNumber,
    required this.ayahNumber,
    required this.maxAyahs,
    required this.onSurahChanged,
    required this.onAyahChanged,
  });

  final String label;
  final int surahNumber;
  final int ayahNumber;
  final int maxAyahs;
  final ValueChanged<int> onSurahChanged;
  final ValueChanged<int> onAyahChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            initialValue: surahNumber,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(),
            ),
            items: [
              for (final s in SurahIndexData.allSurahs)
                DropdownMenuItem(
                  value: s.number,
                  child: Text(
                    '${toArabicDigits(s.number)}. ${s.nameAr}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) onSurahChanged(value);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<int>(
            initialValue: ayahNumber,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(),
            ),
            items: [
              for (int a = 1; a <= maxAyahs; a++)
                DropdownMenuItem(
                  value: a,
                  child: Text(
                    'آية ${toArabicDigits(a)}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) onAyahChanged(value);
            },
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 3. نافذة مؤقت الإيقاف التلقائي (زمن محدد / نهاية الصفحة أو السورة / بعد عدد)
// =============================================================================

Future<void> showSleepTimerSheet(BuildContext context) {
  return _showResponsiveAudioModal(
    context: context,
    maxDialogWidth: 560,
    maxDialogHeight: 620,
    child: const _SleepTimerBody(),
  );
}

class _SleepTimerBody extends StatefulWidget {
  const _SleepTimerBody();

  @override
  State<_SleepTimerBody> createState() => _SleepTimerBodyState();
}

class _SleepTimerBodyState extends State<_SleepTimerBody> {
  int _customMinutes = 60;
  int _repeatStopCount = 5;

  static const List<int> _presetMinutes = <int>[5, 10, 15, 30, 45, 60, 90];
  static const List<int> _repeatPresets = <int>[1, 3, 5, 7, 10, 20];

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final theme = Theme.of(context);
    final audio = QuranAudioController.instance;

    return ListenableBuilder(
      key: const ValueKey('sleep_timer_sheet'),
      listenable: audio,
      builder: (context, _) {
        final timerState = audio.sleepTimer;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.bedtime_rounded, color: customColors.navActive),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'مؤقت إيقاف التلاوة',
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

                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (timerState.isActive) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: customColors.navActive.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: customColors.navActive.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.timer_rounded,
                                  color: customColors.navActive,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'المؤقت النشط: ${timerState.shortLabelAr}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: customColors.textPrimary,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  key: const ValueKey('sleep_timer_cancel_btn'),
                                  onPressed: audio.cancelSleepTimer,
                                  child: const Text('إلغاء المؤقت'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        _SectionTitle('الإيقاف بعد مدة زمنية'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final mins in _presetMinutes)
                              ActionChip(
                                key: ValueKey('sleep_preset_${mins}m'),
                                label: Text(
                                  mins == 60
                                      ? 'ساعة (٦٠ د)'
                                      : '${toArabicDigits(mins)} دقيقة',
                                ),
                                onPressed: () {
                                  audio.setSleepTimerDuration(
                                    Duration(minutes: mins),
                                  );
                                  Navigator.of(context).pop();
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: customColors.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: customColors.cardBorder),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'مدة مخصصة:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: _customMinutes > 5
                                        ? () => setState(
                                            () => _customMinutes =
                                                (_customMinutes - 5).clamp(
                                                  1,
                                                  180,
                                                ),
                                          )
                                        : null,
                                    icon: const Icon(Icons.remove_rounded),
                                  ),
                                  Text(
                                    '${toArabicDigits(_customMinutes)} دقيقة',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: customColors.navActive,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: _customMinutes < 180
                                        ? () => setState(
                                            () => _customMinutes =
                                                (_customMinutes + 5).clamp(
                                                  1,
                                                  180,
                                                ),
                                          )
                                        : null,
                                    icon: const Icon(Icons.add_rounded),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _customMinutes.toDouble(),
                                min: 1,
                                max: 180,
                                divisions: 179,
                                onChanged: (v) =>
                                    setState(() => _customMinutes = v.round()),
                              ),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.tonal(
                                  key: const ValueKey(
                                    'sleep_timer_custom_apply_btn',
                                  ),
                                  onPressed: () {
                                    audio.setSleepTimerDuration(
                                      Duration(minutes: _customMinutes),
                                    );
                                    Navigator.of(context).pop();
                                  },
                                  child: Text(
                                    'تفعيل مؤقت ${toArabicDigits(_customMinutes)} دقيقة',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),
                        _SectionTitle('الإيقاف عند حد قرآني أو عدد تكرارات'),
                        const SizedBox(height: 8),
                        Card(
                          margin: EdgeInsets.zero,
                          child: Column(
                            children: [
                              ListTile(
                                key: const ValueKey('sleep_timer_end_page'),
                                leading: Icon(
                                  Icons.auto_stories_rounded,
                                  color: customColors.navActive,
                                ),
                                title: const Text(
                                  'الإيقاف عند نهاية الصفحة الحالية',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                trailing:
                                    timerState.mode ==
                                        SleepTimerMode.afterCurrentPage
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        color: customColors.navActive,
                                      )
                                    : null,
                                onTap: () {
                                  audio.setSleepTimerAfterCurrentPage();
                                  Navigator.of(context).pop();
                                },
                              ),
                              const Divider(height: 1),
                              ListTile(
                                key: const ValueKey('sleep_timer_end_surah'),
                                leading: Icon(
                                  Icons.menu_book_rounded,
                                  color: customColors.navActive,
                                ),
                                title: const Text(
                                  'الإيقاف عند نهاية السورة الحالية',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                trailing:
                                    timerState.mode ==
                                        SleepTimerMode.afterCurrentSurah
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        color: customColors.navActive,
                                      )
                                    : null,
                                onTap: () {
                                  audio.setSleepTimerAfterCurrentSurah();
                                  Navigator.of(context).pop();
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: customColors.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: customColors.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'الإيقاف بعد عدد آيات / تكرارات:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: _repeatStopCount > 1
                                        ? () => setState(
                                            () => _repeatStopCount--,
                                          )
                                        : null,
                                    icon: const Icon(Icons.remove_rounded),
                                  ),
                                  Text(
                                    toArabicDigits(_repeatStopCount),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: customColors.navActive,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        setState(() => _repeatStopCount++),
                                    icon: const Icon(Icons.add_rounded),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final c in _repeatPresets)
                                    ChoiceChip(
                                      label: Text(toArabicDigits(c)),
                                      selected: _repeatStopCount == c,
                                      onSelected: (_) =>
                                          setState(() => _repeatStopCount = c),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.tonal(
                                  key: const ValueKey(
                                    'sleep_timer_repeats_apply_btn',
                                  ),
                                  onPressed: () {
                                    audio.setSleepTimerAfterRepeats(
                                      _repeatStopCount,
                                    );
                                    Navigator.of(context).pop();
                                  },
                                  child: Text(
                                    'الإيقاف بعد ${toArabicDigits(_repeatStopCount)} تلاوة',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

// =============================================================================
// 4. نافذة تحميل السور والصفحات للاستماع بدون إنترنت (أوفلاين)
// =============================================================================

Future<void> showAudioDownloadsSheet(
  BuildContext context, {
  required int currentSurahNumber,
  required int currentPage,
}) {
  return _showResponsiveAudioModal(
    context: context,
    maxDialogWidth: 680,
    maxDialogHeight: 700,
    child: _AudioDownloadsBody(
      currentSurahNumber: currentSurahNumber,
      currentPage: currentPage,
    ),
  );
}

class _AudioDownloadsBody extends StatefulWidget {
  const _AudioDownloadsBody({
    required this.currentSurahNumber,
    required this.currentPage,
  });

  final int currentSurahNumber;
  final int currentPage;

  @override
  State<_AudioDownloadsBody> createState() => _AudioDownloadsBodyState();
}

class _AudioDownloadsBodyState extends State<_AudioDownloadsBody> {
  final TextEditingController _searchController = TextEditingController();
  late String _selectedReciterId;

  @override
  void initState() {
    super.initState();
    _selectedReciterId = QuranAudioController.instance.reciter.id;
    unawaited(
      AudioOfflineManager.instance.refreshReciterIndex(_selectedReciterId),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final theme = Theme.of(context);
    final offline = AudioOfflineManager.instance;

    return ListenableBuilder(
      key: const ValueKey('audio_downloads_sheet'),
      listenable: offline,
      builder: (context, _) {
        final reciter = QuranReciters.byId(_selectedReciterId);
        final bytes = offline.reciterBytes(reciter.id);
        final surahCount = offline.downloadedSurahsCount(reciter.id);
        final supportsOffline = offline.supportsPersistentFiles;
        final filteredSurahs = SurahIndexData.search(
          query: _searchController.text,
        );
        final currentSurahMeta =
            SurahIndexData.allSurahs[widget.currentSurahNumber - 1];
        final pageTaskKey = AudioOfflineManager.pageTaskKey(
          reciter.id,
          widget.currentPage,
        );
        final pageProgress = offline.progressForTask(pageTaskKey);
        final isPageDownloaded = offline.isPageDownloaded(
          reciter.id,
          widget.currentPage,
        );

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.download_for_offline_rounded,
                      color: customColors.navActive,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تحميل التلاوات أوفلاين',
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
                const SizedBox(height: 6),

                // اختيار القارئ وحجم التخزين المستخدم
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: reciter.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'القارئ',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final r in QuranReciters.all)
                            DropdownMenuItem(
                              value: r.id,
                              child: Text(
                                '${r.nameAr} (${r.style.labelAr})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                        ],
                        onChanged: (id) {
                          if (id == null) return;
                          setState(() => _selectedReciterId = id);
                          unawaited(offline.refreshReciterIndex(id));
                        },
                      ),
                    ),
                    if (bytes > 0) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'حذف جميع تلاوات هذا القارئ',
                        onPressed: () => offline.deleteReciter(reciter.id),
                        icon: Icon(
                          Icons.delete_sweep_rounded,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'المحفوظ لهذا القارئ: ${toArabicDigits(surahCount)} سورة كاملة • ${AudioOfflineManager.formatBytesAr(bytes)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: customColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                if (!supportsOffline) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: customColors.chipBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: customColors.cardBorder),
                    ),
                    child: const Text(
                      'الحفظ الدائم للملفات متاح على تطبيقات Android و iOS و macOS. على الويب تعمل التلاوة عبر البث المباشر.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],

                // زر تحميل الصفحة الحالية سريعاً
                if (supportsOffline) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: customColors.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: customColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isPageDownloaded
                              ? Icons.offline_pin_rounded
                              : Icons.auto_stories_rounded,
                          color: customColors.navActive,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الصفحة الحالية (${toArabicDigits(widget.currentPage)}) • ${currentSurahMeta.fullNameAr}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              if (pageProgress != null)
                                LinearProgressIndicator(
                                  value: pageProgress.fraction,
                                  minHeight: 3,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (pageProgress != null)
                          TextButton(
                            onPressed: () =>
                                offline.cancelDownload(pageTaskKey),
                            child: const Text('إلغاء'),
                          )
                        else if (isPageDownloaded)
                          Text(
                            'محفوظة',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: customColors.navActive,
                            ),
                          )
                        else
                          FilledButton.tonal(
                            onPressed: () => offline.downloadPage(
                              reciter,
                              widget.currentPage,
                            ),
                            child: const Text('تحميل الصفحة'),
                          ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 8),
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'ابحث عن سورة للتحميل...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // قائمة السور الـ ١١٤
                Expanded(
                  child: ListView.separated(
                    itemCount: filteredSurahs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final surah = filteredSurahs[index];
                      final taskKey = AudioOfflineManager.surahTaskKey(
                        reciter.id,
                        surah.number,
                      );
                      final progress = offline.progressForTask(taskKey);
                      final isDownloaded = offline.isSurahDownloaded(
                        reciter.id,
                        surah.number,
                      );
                      final downloadedAyahs = offline
                          .downloadedAyahCountForSurah(
                            reciter.id,
                            surah.number,
                          );

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: customColors.cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDownloaded
                                ? customColors.navActive.withValues(alpha: 0.45)
                                : customColors.cardBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: customColors.chipBg,
                              child: Text(
                                toArabicDigits(surah.number),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: customColors.navActive,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    surah.fullNameAr,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    progress != null
                                        ? 'جاري التحميل: ${toArabicDigits(progress.completed)} / ${toArabicDigits(progress.total)}'
                                        : isDownloaded
                                        ? 'متاحة أوفلاين (${toArabicDigits(surah.versesCount)} آية)'
                                        : downloadedAyahs > 0
                                        ? 'محفوظ ${toArabicDigits(downloadedAyahs)} من ${toArabicDigits(surah.versesCount)} آية'
                                        : '${toArabicDigits(surah.versesCount)} آية',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: customColors.textSecondary,
                                    ),
                                  ),
                                  if (progress != null) ...[
                                    const SizedBox(height: 4),
                                    LinearProgressIndicator(
                                      value: progress.fraction,
                                      minHeight: 3,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!supportsOffline)
                              Icon(
                                Icons.cloud_queue_rounded,
                                size: 20,
                                color: customColors.textMuted,
                              )
                            else if (progress != null)
                              IconButton(
                                tooltip: 'إلغاء التحميل',
                                onPressed: () =>
                                    offline.cancelDownload(taskKey),
                                icon: const Icon(Icons.close_rounded),
                              )
                            else if (isDownloaded)
                              IconButton(
                                tooltip: 'حذف السورة من الجهاز',
                                onPressed: () =>
                                    offline.deleteSurah(reciter.id, surah.number),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: theme.colorScheme.error,
                                ),
                              )
                            else
                              IconButton(
                                key: ValueKey(
                                  'download_surah_btn_${surah.number}',
                                ),
                                tooltip: 'تحميل السورة',
                                onPressed: () =>
                                    offline.downloadSurah(reciter, surah.number),
                                icon: Icon(
                                  Icons.download_rounded,
                                  color: customColors.navActive,
                                ),
                              ),
                          ],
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: context.colors.textSecondary,
      ),
    );
  }
}
