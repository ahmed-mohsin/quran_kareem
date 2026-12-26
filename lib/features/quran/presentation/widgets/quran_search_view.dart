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
import '../../../../core/theme/quran_font_family.dart';
import '../../../../core/utils/share_service.dart';
import '../../audio/quran_audio_controller.dart';
import '../../data/quran_repository.dart';
import '../../data/quran_search_engine.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';
import 'ayah_action_popover.dart';
import 'ayah_share_image_sheet.dart';
import 'mushaf_page_card.dart';
import 'quran_playlist_sheet.dart';

/// واجهة البحث الشامل بالكلمة أو العبارة في المصحف كله (٦٢٣٦ آية • ٦٠٤ صفحة)
/// تصلح للعرض داخل نافذة منبثقة من شاشة القراءة أو مدمجة داخل شاشة الفهرس.
class QuranSearchView extends StatefulWidget {
  const QuranSearchView({
    super.key,
    required this.onSelectAyah,
    this.currentSurahNumber,
    this.externalQuery,
    this.onPickSuggestion,
    this.autofocus = true,
    this.showHeader = true,
    this.onClose,
  });

  final ValueChanged<AyahSearchResult> onSelectAyah;
  final int? currentSurahNumber;

  /// عند التضمين داخل شاشة الفهرس التي تملك شريط بحث علوي خاص بها
  final String? externalQuery;
  final ValueChanged<String>? onPickSuggestion;
  final bool autofocus;
  final bool showHeader;
  final VoidCallback? onClose;

  @override
  State<QuranSearchView> createState() => _QuranSearchViewState();
}

class _QuranSearchViewState extends State<QuranSearchView> {
  static const List<String> _suggestedQueries = <String>[
    'محمد',
    'يوسف',
    'أحمد',
    'محسن',
    'أنس',
    'الصبر',
    'الرحمن',
    'الصلاة',
    'الجنة',
    'الله لا إله إلا هو',
    'إن مع العسر يسرا',
    'يا أيها الذين آمنوا',
    'رب العالمين',
    'الوالدين',
    'الكتاب',
  ];

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String _internalQuery = '';
  bool _exactWordOnly = false;
  int? _selectedSurahFilter;
  List<String> _recentSearches = <String>[];

  String get _effectiveQuery => widget.externalQuery ?? _internalQuery;

  @override
  void initState() {
    super.initState();
    _recentSearches = UserSettingsStorage.instance.recentQuranSearches;
    if (!QuranRepository.instance.isLoaded) {
      unawaited(QuranRepository.instance.ensureLoaded());
    }
  }

  @override
  void didUpdateWidget(covariant QuranSearchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.externalQuery != oldWidget.externalQuery) {
      // إعادة ضبط تصفية السورة الفرعية عند تغير عبارة البحث الخارجية
      _selectedSurahFilter = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _applyQuery(String query) {
    final trimmed = query.trim();
    if (widget.externalQuery != null) {
      widget.onPickSuggestion?.call(trimmed);
      setState(() => _selectedSurahFilter = null);
      return;
    }
    _searchController.text = trimmed;
    _searchController.selection = TextSelection.collapsed(
      offset: trimmed.length,
    );
    setState(() {
      _internalQuery = trimmed;
      _selectedSurahFilter = null;
    });
  }

  Future<void> _recordRecentSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    await UserSettingsStorage.instance.addRecentQuranSearch(trimmed);
    if (mounted) {
      setState(() {
        _recentSearches = UserSettingsStorage.instance.recentQuranSearches;
      });
    }
  }

  Future<void> _removeRecentSearch(String query) async {
    await UserSettingsStorage.instance.removeRecentQuranSearch(query);
    if (mounted) {
      setState(() {
        _recentSearches = UserSettingsStorage.instance.recentQuranSearches;
      });
    }
  }

  Future<void> _clearRecentSearches() async {
    await UserSettingsStorage.instance.clearRecentQuranSearches();
    if (mounted) {
      setState(() => _recentSearches = <String>[]);
    }
  }

  void _handleSelectHit(QuranSearchHit hit) {
    unawaited(_recordRecentSearch(_effectiveQuery));
    widget.onSelectAyah(hit.entry);
  }

  void _handlePlayHit(QuranSearchHit hit) {
    unawaited(_recordRecentSearch(_effectiveQuery));
    final audio = QuranAudioController.instance;
    final activeSurah = audio.currentAyah?.surahNumber;
    if (audio.hasActiveSession &&
        activeSurah != null &&
        activeSurah != hit.surahNumber) {
      unawaited(
        showAyahPlayChoiceSheet(
          context,
          surahNumber: hit.surahNumber,
          surahName: hit.surahName,
          ayahNumber: hit.entry.ayah.number,
          onAddedToPlaylist: () {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
                content: Text('تمت إضافة ${hit.surahName} إلى قائمة التشغيل'),
              ),
            );
          },
        ),
      );
      return;
    }
    unawaited(
      audio.playAyah(
        surahNumber: hit.surahNumber,
        ayahNumber: hit.entry.ayah.number,
        exitPlaylist: !audio.isPlaylistMode,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(
          'جاري تلاوة ${hit.surahName} • آية ${toArabicDigits(hit.entry.ayah.number)}',
        ),
      ),
    );
  }

  void _handleOpenTafsir(QuranSearchHit hit) {
    unawaited(_recordRecentSearch(_effectiveQuery));
    showAyahTafsirSheet(
      context,
      AyahTapSelection(
        pageNumber: hit.pageNumber,
        surahNumber: hit.surahNumber,
        surahName: hit.surahName,
        ayah: hit.entry.ayah,
        globalTapPosition: Offset.zero,
      ),
    );
  }

  Future<void> _handleCopyHit(QuranSearchHit hit) async {
    final ayah = hit.entry.ayah;
    final formatted =
        '﴿${ayah.text}﴾ [${hit.surahName}: ${toArabicDigits(ayah.number)}]';
    await Clipboard.setData(ClipboardData(text: formatted));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(
          'تم نسخ ${hit.surahName} • آية ${toArabicDigits(ayah.number)}',
        ),
      ),
    );
  }

  void _handleShareHit(QuranSearchHit hit) {
    final ayah = hit.entry.ayah;
    unawaited(
      showAyahShareSheet(
        context: context,
        surahNumber: hit.surahNumber,
        surahName: hit.surahName,
        ayahNumber: ayah.number,
        ayahText: ayah.text,
        pageNumber: hit.pageNumber,
        onShareCompleted: (outcome) {
          if (!mounted || outcome == ShareOutcome.shared) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
              content: Text(
                'تم نسخ ${hit.surahName} • آية ${toArabicDigits(ayah.number)} للمشاركة',
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final currentSurahMeta = widget.currentSurahNumber != null
        ? SurahIndexData.allSurahs[(widget.currentSurahNumber! - 1).clamp(
            0,
            113,
          )]
        : null;

    return ListenableBuilder(
      listenable: QuranRepository.instance,
      builder: (context, _) {
        final query = _effectiveQuery.trim();
        final isRepoLoaded = QuranRepository.instance.isLoaded;
        final response = query.isEmpty
            ? QuranSearchResponse.empty
            : QuranRepository.instance.searchQuran(
                query,
                surahNumber: _selectedSurahFilter,
                exactWordOnly: _exactWordOnly,
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. العنوان العلوي للنافذة
            if (widget.showHeader) ...[
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: customColors.navActive.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.manage_search_rounded,
                      color: customColors.navActive,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'البحث في المصحف الشريف',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 19,
                          ),
                        ),
                        Text(
                          'ابحث بأي كلمة أو عبارة في ٦٢٣٦ آية بدون تشكيل',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: customColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onClose != null)
                    IconButton(
                      key: const ValueKey('quran_search_close_btn'),
                      tooltip: 'إغلاق',
                      onPressed: widget.onClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],

            // 2. حقل إدخال البحث بالكلمة (عندما لا يكون البحث مدمجاً بشريط خارجي)
            if (widget.externalQuery == null) ...[
              TextField(
                key: const ValueKey('quran_search_input'),
                controller: _searchController,
                focusNode: _searchFocusNode,
                autofocus: widget.autofocus,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  setState(() {
                    _internalQuery = value;
                    if (_selectedSurahFilter != null &&
                        _selectedSurahFilter != widget.currentSurahNumber) {
                      _selectedSurahFilter = null;
                    }
                  });
                },
                onSubmitted: _recordRecentSearch,
                decoration: InputDecoration(
                  hintText: 'اكتب كلمة أو جزءاً من آية... (مثل: الصبر، الكتاب)',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: customColors.navActive,
                  ),
                  suffixIcon: _internalQuery.isNotEmpty
                      ? IconButton(
                          key: const ValueKey('quran_search_clear_btn'),
                          tooltip: 'مسح البحث',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _internalQuery = '';
                              _selectedSurahFilter = null;
                            });
                            _searchFocusNode.requestFocus();
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                  filled: true,
                  fillColor: customColors.cardBg,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: customColors.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: customColors.cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: customColors.navActive,
                      width: 1.6,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            // 3. شريط خيارات البحث (نطاق المصحف كله / السورة الحالية / كلمة مطابقة تماماً)
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    key: const ValueKey('quran_search_scope_all'),
                    visualDensity: VisualDensity.compact,
                    label: const Text('المصحف كله'),
                    selected: _selectedSurahFilter == null,
                    onSelected: (_) =>
                        setState(() => _selectedSurahFilter = null),
                  ),
                  if (currentSurahMeta != null) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      key: const ValueKey('quran_search_scope_current_surah'),
                      visualDensity: VisualDensity.compact,
                      label: Text('سورة ${currentSurahMeta.nameAr}'),
                      selected: _selectedSurahFilter == currentSurahMeta.number,
                      onSelected: (selected) => setState(
                        () => _selectedSurahFilter = selected
                            ? currentSurahMeta.number
                            : null,
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  FilterChip(
                    key: const ValueKey('quran_search_exact_chip'),
                    visualDensity: VisualDensity.compact,
                    label: const Text('كلمة مطابقة تماماً'),
                    selected: _exactWordOnly,
                    onSelected: (selected) =>
                        setState(() => _exactWordOnly = selected),
                  ),
                ],
              ),
            ),

            // مؤشر تحميل فهرس المصحف إن لم يكتمل بعد
            if (!isRepoLoaded) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                minHeight: 2.5,
                borderRadius: BorderRadius.circular(2),
              ),
            ],

            const SizedBox(height: 10),

            // 4. جسم النتائج أو المقترحات السريعة
            Expanded(
              child: query.isEmpty
                  ? _buildEmptyQueryContent(context, customColors)
                  : _buildResultsContent(
                      context,
                      query: query,
                      response: response,
                      customColors: customColors,
                      mushafColors: mushafColors,
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyQueryContent(
    BuildContext context,
    AppCustomColors customColors,
  ) {
    final theme = Theme.of(context);
    return ListView(
      children: [
        if (_recentSearches.isNotEmpty) ...[
          Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 18,
                color: customColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'عمليات البحث الأخيرة',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: customColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('quran_search_clear_history_btn'),
                onPressed: _clearRecentSearches,
                child: const Text('مسح الكل'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final term in _recentSearches)
                InputChip(
                  label: Text(term),
                  avatar: Icon(
                    Icons.history_rounded,
                    size: 16,
                    color: customColors.navActive,
                  ),
                  onPressed: () => _applyQuery(term),
                  onDeleted: () => _removeRecentSearch(term),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        Text(
          'أمثلة سريعة للبحث في المصحف',
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: customColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final suggestion in _suggestedQueries)
              ActionChip(
                avatar: Icon(
                  Icons.search_rounded,
                  size: 15,
                  color: customColors.navActive,
                ),
                label: Text(suggestion),
                onPressed: () => _applyQuery(suggestion),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: customColors.pillBg.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: customColors.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.tips_and_updates_outlined,
                size: 20,
                color: customColors.navActive,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'يمكنك البحث بكلمة واحدة أو عدة كلمات بدون تشكيل، ويدعم البحث الرسم الإملائي والعثماني تلقائياً (مثل: الصلاة، الكتاب، العالمين، إبراهيم، يا أيها الذين آمنوا).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: customColors.textSecondary,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResultsContent(
    BuildContext context, {
    required String query,
    required QuranSearchResponse response,
    required AppCustomColors customColors,
    required MushafThemeColors mushafColors,
  }) {
    final theme = Theme.of(context);
    final totalAllSurahs = response.surahBreakdown.fold<int>(
      0,
      (sum, item) => sum + item.count,
    );

    if (response.hits.isEmpty && totalAllSurahs == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 50,
                color: customColors.textMuted,
              ),
              const SizedBox(height: 10),
              Text(
                'لا توجد آيات مطابقة للبحث "$query"',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: customColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _exactWordOnly
                    ? 'جرّب إلغاء خيار "كلمة مطابقة تماماً" أو استخدام كلمة أقصر.'
                    : 'تأكد من تهجئة الكلمة أو جرّب البحث بجزء من الآية.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: customColors.textSecondary,
                ),
              ),
              if (_exactWordOnly) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => _exactWordOnly = false),
                  child: const Text('إلغاء التطابق التام والبحث مجدداً'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final selectedSurahMeta = _selectedSurahFilter != null
        ? SurahIndexData.allSurahs[(_selectedSurahFilter! - 1).clamp(0, 113)]
        : null;

    final summaryText = selectedSurahMeta != null
        ? 'تم العثور على ${toArabicDigits(response.totalMatches)} آية في ${selectedSurahMeta.fullNameAr}'
              '${totalAllSurahs > response.totalMatches ? ' (من أصل ${toArabicDigits(totalAllSurahs)} في المصحف)' : ''}'
        : 'تم العثور على ${toArabicDigits(response.totalMatches)} آية في ${toArabicDigits(response.matchedSurahsCount)} سورة';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // شريط ملخص عدد النتائج
        Container(
          key: const ValueKey('quran_search_summary'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: customColors.pillBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: customColors.cardBorder),
          ),
          child: Row(
            children: [
              Icon(
                Icons.format_list_bulleted_rounded,
                size: 16,
                color: customColors.navActive,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  summaryText,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: customColors.textPrimary,
                  ),
                ),
              ),
              if (_selectedSurahFilter != null && totalAllSurahs > 0)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _selectedSurahFilter = null),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      'عرض الكل',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: customColors.navActive,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // شريط التصفية السريعة حسب السور المطابقة (يظهر عند وجود أكثر من سورة)
        if (response.surahBreakdown.length > 1) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: response.surahBreakdown.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text('الكل (${toArabicDigits(totalAllSurahs)})'),
                    selected: _selectedSurahFilter == null,
                    onSelected: (_) =>
                        setState(() => _selectedSurahFilter = null),
                  );
                }
                final item = response.surahBreakdown[index - 1];
                final shortName = item.surahName.replaceFirst('سورة ', '');
                return ChoiceChip(
                  key: ValueKey('quran_search_surah_chip_${item.surahNumber}'),
                  visualDensity: VisualDensity.compact,
                  label: Text('$shortName (${toArabicDigits(item.count)})'),
                  selected: _selectedSurahFilter == item.surahNumber,
                  onSelected: (selected) => setState(
                    () =>
                        _selectedSurahFilter = selected ? item.surahNumber : null,
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 10),

        // في حال عدم وجود نتائج في السورة المختارة لكن توجد نتائج في سور أخرى
        if (response.hits.isEmpty && selectedSurahMeta != null)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.filter_alt_off_rounded,
                    size: 42,
                    color: customColors.textMuted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'لا توجد نتائج لـ "$query" في ${selectedSurahMeta.fullNameAr}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'توجد ${toArabicDigits(totalAllSurahs)} آية مطابقة في سور أخرى من المصحف.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: customColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: () =>
                        setState(() => _selectedSurahFilter = null),
                    child: const Text('عرض النتائج في المصحف كله'),
                  ),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              key: const ValueKey('quran_search_results_list'),
              itemCount: response.hits.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final hit = response.hits[index];
                return _AyahSearchResultCard(
                  hit: hit,
                  query: query,
                  exactWordOnly: _exactWordOnly,
                  onTap: () => _handleSelectHit(hit),
                  onPlay: () => _handlePlayHit(hit),
                  onOpenTafsir: () => _handleOpenTafsir(hit),
                  onCopy: () => _handleCopyHit(hit),
                  onShare: () => _handleShareHit(hit),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// بطاقة نتيجة آية قرآنية مع إبراز الكلمات المطابقة وإجراءات سريعة (قراءة، تفسير، نسخ)
class _AyahSearchResultCard extends StatelessWidget {
  const _AyahSearchResultCard({
    required this.hit,
    required this.query,
    required this.exactWordOnly,
    required this.onTap,
    required this.onPlay,
    required this.onOpenTafsir,
    required this.onCopy,
    required this.onShare,
  });

  final QuranSearchHit hit;
  final String query;
  final bool exactWordOnly;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback onOpenTafsir;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final quranFont = FontScaleScope.of(context).quranFont;
    final ayah = hit.entry.ayah;
    final rawText = quranFont == QuranFontFamily.uthmanicWarsh
        ? ayah.text.replaceAll('\u0671', '\u0627')
        : ayah.text;

    final highlightRanges = QuranSearchEngine.findHighlightRanges(
      rawText,
      query,
      exactWordOnly: exactWordOnly,
    );

    final spans = <InlineSpan>[];
    int cursor = 0;
    for (final range in highlightRanges) {
      if (range.start > cursor) {
        spans.add(TextSpan(text: rawText.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: rawText.substring(range.start, range.end),
          style: TextStyle(
            color: customColors.navActive,
            backgroundColor: mushafColors.ornamentGold.withValues(alpha: 0.28),
          ),
        ),
      );
      cursor = range.end;
    }
    if (cursor < rawText.length) {
      spans.add(TextSpan(text: rawText.substring(cursor)));
    }
    spans.add(
      TextSpan(
        text: ' ﴿${toArabicDigits(ayah.number)}﴾',
        style: TextStyle(
          color: mushafColors.ornamentGold,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Material(
      key: ValueKey('quran_search_hit_${hit.surahNumber}_${ayah.number}'),
      color: customColors.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: customColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ترويسة البطاقة: السورة والآية والصفحة + أزرار سريعة
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: customColors.navActive.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${hit.surahName} • آية ${toArabicDigits(ayah.number)}',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: customColors.navActive,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: customColors.chipBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: customColors.divider),
                          ),
                          child: Text(
                            'ص ${toArabicDigits(hit.pageNumber)} • ج ${toArabicDigits(hit.juzNumber)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: customColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  _CompactCardActionButton(
                    icon: Icons.play_arrow_rounded,
                    tooltip: 'تلاوة الآية',
                    onTap: onPlay,
                  ),
                  const SizedBox(width: 2),
                  _CompactCardActionButton(
                    icon: Icons.menu_book_rounded,
                    tooltip: 'تفسير الآية',
                    onTap: onOpenTafsir,
                  ),
                  const SizedBox(width: 2),
                  _CompactCardActionButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'نسخ الآية',
                    onTap: onCopy,
                  ),
                  const SizedBox(width: 2),
                  _CompactCardActionButton(
                    icon: Icons.share_rounded,
                    tooltip: 'مشاركة الآية',
                    onTap: onShare,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // نص الآية بالخط القرآني مع إبراز الكلمات المطابقة
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: quranFont.fontFamily,
                    fontFamilyFallback: AppTheme.quranFontFallback,
                    fontSize: (19.5 * quranFont.sizeMultiplier).clamp(
                      16.0,
                      24.0,
                    ),
                    height: 1.85,
                    color: mushafColors.verseText,
                  ),
                  children: spans,
                ),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactCardActionButton extends StatelessWidget {
  const _CompactCardActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 17, color: customColors.textSecondary),
        ),
      ),
    );
  }
}

/// نافذة منبثقة متجاوبة للبحث في المصحف كله مباشرة من شاشة قراءة المصحف
Future<void> showQuranSearchModal({
  required BuildContext context,
  required ValueChanged<AyahSearchResult> onSelectAyah,
  int? currentSurahNumber,
}) {
  final layout = ResponsiveScope.of(context);
  final responsiveController = ResponsiveScope.controllerOf(context);

  if (layout.screenSize.width >= 720) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final mediaSize = MediaQuery.sizeOf(dialogContext);
        final w = math.min(mediaSize.width * 0.90, 780.0);
        final h = math.min(mediaSize.height * 0.88, 700.0);
        return Dialog(
          key: const ValueKey('quran_search_modal'),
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
            child: SizedBox(
              width: w,
              height: h,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: QuranSearchView(
                  currentSurahNumber: currentSurahNumber,
                  onClose: () => Navigator.of(dialogContext).pop(),
                  onSelectAyah: (result) {
                    Navigator.of(dialogContext).pop();
                    onSelectAyah(result);
                  },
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
        heightFactor: 0.92,
        child: ResponsiveScope(
          info: layout,
          controller: responsiveController,
          child: Padding(
            key: const ValueKey('quran_search_modal'),
            padding: EdgeInsets.fromLTRB(
              16,
              4,
              16,
              16 + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: QuranSearchView(
              currentSurahNumber: currentSurahNumber,
              onClose: () => Navigator.of(sheetContext).pop(),
              onSelectAyah: (result) {
                Navigator.of(sheetContext).pop();
                onSelectAyah(result);
              },
            ),
          ),
        ),
      );
    },
  );
}
