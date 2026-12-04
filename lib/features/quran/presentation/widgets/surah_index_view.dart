import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../data/quran_repository.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';
import 'quran_search_view.dart';

enum _IndexMode { surahs, juzs, ayahs }

/// واجهة فهرس السور والأجزاء المتجاوبة بالكامل:
/// تصلح للعرض كشاشة رئيسية كاملة (في تبويب الفهرس) أو كنافذة منبثقة سريعة فوق المصحف.
class SurahIndexView extends StatefulWidget {
  const SurahIndexView({
    super.key,
    required this.currentPage,
    required this.onSelectPage,
    this.onSelectSurah,
    this.onSelectJuz,
    this.onSelectAyah,
    this.isCompactModal = false,
    this.trailingHeaderActions,
  });

  final int currentPage;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<SurahMetadata>? onSelectSurah;
  final ValueChanged<JuzMetadata>? onSelectJuz;
  final ValueChanged<AyahSearchResult>? onSelectAyah;
  final bool isCompactModal;
  final List<Widget>? trailingHeaderActions;

  @override
  State<SurahIndexView> createState() => _SurahIndexViewState();
}

class _SurahIndexViewState extends State<SurahIndexView> {
  final TextEditingController _searchController = TextEditingController();
  _IndexMode _indexMode = _IndexMode.surahs;
  RevelationPlace? _revelationFilter;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleSelectSurah(SurahMetadata surah) {
    final handler = widget.onSelectSurah;
    if (handler != null) {
      handler(surah);
    } else {
      widget.onSelectPage(surah.startPage);
    }
  }

  void _handleSelectJuz(JuzMetadata juz) {
    final handler = widget.onSelectJuz;
    if (handler != null) {
      handler(juz);
    } else {
      widget.onSelectPage(juz.startPage);
    }
  }

  void _handleSelectAyah(AyahSearchResult result) {
    final handler = widget.onSelectAyah;
    if (handler != null) {
      handler(result);
    } else {
      widget.onSelectPage(result.pageNumber);
    }
  }

  void _setSearchQuery(String value) {
    _searchController.text = value;
    _searchController.selection = TextSelection.collapsed(offset: value.length);
    setState(() => _searchQuery = value);
  }

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final theme = Theme.of(context);
    final customColors = context.colors;
    final currentSurah = SurahIndexData.surahForPage(widget.currentPage);

    final filteredSurahs = SurahIndexData.search(
      query: _searchQuery,
      filterPlace: _revelationFilter,
    );

    final int columns;
    if (widget.isCompactModal) {
      columns = layout.screenSize.width >= 820 ? 2 : 1;
    } else if (layout.screenSize.width >= 1240) {
      columns = 3;
    } else if (layout.screenSize.width >= 680 ||
        layout.foldable.isVerticalSeparation) {
      columns = 2;
    } else {
      columns = 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. رأس الفهرس وأزرار التبديل بين السور والأجزاء
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'فهرس القرآن الكريم',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: widget.isCompactModal ? 20 : null,
                    ),
                  ),
                  Text(
                    'القراءة الحالية: ${currentSurah.fullNameAr} • صفحة ${toArabicDigits(widget.currentPage)}',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: customColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.trailingHeaderActions != null)
              ...widget.trailingHeaderActions!,
          ],
        ),
        const SizedBox(height: 14),

        // 2. شريط البحث الذكي + التبديل بين السور والأجزاء
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    layout.screenSize.width >= 760 && !widget.isCompactModal
                    ? 420
                    : double.infinity,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() {
                  _searchQuery = value;
                  if (value.trim().isNotEmpty &&
                      _indexMode == _IndexMode.juzs) {
                    _indexMode = _IndexMode.surahs;
                  }
                }),
                decoration: InputDecoration(
                  hintText: _indexMode == _IndexMode.ayahs
                      ? 'ابحث بأي كلمة أو عبارة في المصحف كله...'
                      : 'ابحث باسم السورة أو رقم الصفحة أو كلمة في الآيات...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: customColors.navActive,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'مسح البحث',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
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
            ),
            SegmentedButton<_IndexMode>(
              segments: const [
                ButtonSegment(
                  value: _IndexMode.surahs,
                  icon: Icon(Icons.format_list_numbered_rtl_rounded, size: 17),
                  label: Text('السور'),
                ),
                ButtonSegment(
                  value: _IndexMode.juzs,
                  icon: Icon(Icons.grid_view_rounded, size: 17),
                  label: Text('الأجزاء'),
                ),
                ButtonSegment(
                  value: _IndexMode.ayahs,
                  icon: Icon(Icons.manage_search_rounded, size: 17),
                  label: Text('الآيات'),
                ),
              ],
              selected: {_indexMode},
              onSelectionChanged: (sel) {
                setState(() => _indexMode = sel.first);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. في وضع السور: تصنيفات (مكية / مدنية) + وصول سريع للسور المتكررة
        if (_indexMode == _IndexMode.surahs) ...[
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('كل السور'),
                  selected: _revelationFilter == null,
                  onSelected: (_) => setState(() => _revelationFilter = null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('مكية (٨٦)'),
                  selected: _revelationFilter == RevelationPlace.makkah,
                  onSelected: (_) => setState(
                    () => _revelationFilter =
                        _revelationFilter == RevelationPlace.makkah
                        ? null
                        : RevelationPlace.makkah,
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('مدنية (٢٨)'),
                  selected: _revelationFilter == RevelationPlace.madinah,
                  onSelected: (_) => setState(
                    () => _revelationFilter =
                        _revelationFilter == RevelationPlace.madinah
                        ? null
                        : RevelationPlace.madinah,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: VerticalDivider(width: 1),
                ),
                for (final surahNum
                    in SurahIndexData.quickAccessSurahNumbers) ...[
                  Builder(
                    builder: (context) {
                      final surah = SurahIndexData.allSurahs[surahNum - 1];
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ActionChip(
                          label: Text(surah.nameAr),
                          onPressed: () => _handleSelectSurah(surah),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // زر انتقال سريع للبحث في جميع آيات المصحف عند الكتابة في وضع السور
        if (_indexMode == _IndexMode.surahs && _searchQuery.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ListenableBuilder(
              listenable: QuranRepository.instance,
              builder: (context, _) {
                final ayahMatches = QuranRepository.instance
                    .searchQuran(_searchQuery)
                    .totalMatches;
                return Material(
                  color: customColors.pillBg,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: const ValueKey('surah_index_search_in_ayahs_btn'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _indexMode = _IndexMode.ayahs),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: customColors.navActive.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.manage_search_rounded,
                            size: 18,
                            color: customColors.navActive,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'البحث عن "${_searchQuery.trim()}" في آيات المصحف كله',
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: customColors.textPrimary,
                              ),
                            ),
                          ),
                          if (ayahMatches > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: customColors.navActive.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${toArabicDigits(ayahMatches)} آية',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: customColors.navActive,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 18,
                            color: customColors.navActive,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

        // 4. القائمة أو الشبكة المتجاوبة للسور أو الأجزاء أو بحث الآيات
        Expanded(
          child: switch (_indexMode) {
            _IndexMode.surahs => _buildSurahsGrid(
              context,
              surahs: filteredSurahs,
              columns: columns,
              activeSurahNumber: currentSurah.number,
            ),
            _IndexMode.juzs => _buildJuzsGrid(
              context,
              columns: columns,
              activeJuzNumber: SurahIndexData.juzForPage(widget.currentPage),
            ),
            _IndexMode.ayahs => QuranSearchView(
              currentSurahNumber: currentSurah.number,
              externalQuery: _searchQuery,
              onPickSuggestion: _setSearchQuery,
              showHeader: false,
              autofocus: false,
              onSelectAyah: _handleSelectAyah,
            ),
          },
        ),
      ],
    );
  }

  Widget _buildSurahsGrid(
    BuildContext context, {
    required List<SurahMetadata> surahs,
    required int columns,
    required int activeSurahNumber,
  }) {
    if (surahs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 48,
              color: context.colors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              'لا توجد سورة مطابقة للبحث "$_searchQuery"',
              style: TextStyle(color: context.colors.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => setState(() => _indexMode = _IndexMode.ayahs),
              icon: const Icon(Icons.manage_search_rounded, size: 18),
              label: const Text('ابحث في آيات المصحف كله'),
            ),
          ],
        ),
      );
    }

    if (columns <= 1) {
      return ListView.separated(
        itemCount: surahs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final surah = surahs[index];
          return _SurahTileCard(
            surah: surah,
            isActive: surah.number == activeSurahNumber,
            onTap: () => _handleSelectSurah(surah),
          );
        },
      );
    }

    final rowCount = (surahs.length / columns).ceil();
    return ListView.separated(
      itemCount: rowCount,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, rowIndex) {
        return Row(
          children: [
            for (int col = 0; col < columns; col++) ...[
              if (col > 0) const SizedBox(width: 10),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final idx = rowIndex * columns + col;
                    if (idx >= surahs.length) return const SizedBox.shrink();
                    final surah = surahs[idx];
                    return _SurahTileCard(
                      surah: surah,
                      isActive: surah.number == activeSurahNumber,
                      onTap: () => _handleSelectSurah(surah),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildJuzsGrid(
    BuildContext context, {
    required int columns,
    required int activeJuzNumber,
  }) {
    const juzs = SurahIndexData.allJuzs;
    final rowCount = (juzs.length / columns).ceil();

    return ListView.separated(
      itemCount: rowCount,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, rowIndex) {
        return Row(
          children: [
            for (int col = 0; col < columns; col++) ...[
              if (col > 0) const SizedBox(width: 10),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final idx = rowIndex * columns + col;
                    if (idx >= juzs.length) return const SizedBox.shrink();
                    final juz = juzs[idx];
                    return _JuzTileCard(
                      juz: juz,
                      isActive: juz.number == activeJuzNumber,
                      onTap: () => _handleSelectJuz(juz),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// بطاقة السورة الواحدة مع نجمة إسلامية ثمانية تحمل رقم السورة وتفاصيلها
class _SurahTileCard extends StatelessWidget {
  const _SurahTileCard({
    required this.surah,
    required this.isActive,
    required this.onTap,
  });

  final SurahMetadata surah;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final isMakki = surah.revelationPlace == RevelationPlace.makkah;

    return Material(
      color: isActive ? customColors.pillBg : customColors.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActive
                  ? customColors.navActive
                  : customColors.cardBorder,
              width: isActive ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              // شارة رقم السورة بالنجمة الإسلامية الثمانية
              _IslamicStarNumberBadge(
                number: surah.number,
                accentColor: isActive
                    ? customColors.navActive
                    : mushafColors.ornamentGold,
                textColor: customColors.textPrimary,
              ),
              const SizedBox(width: 12),

              // اسم السورة وتفاصيل النزول وعدد الآيات
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            surah.fullNameAr,
                            overflow: TextOverflow.ellipsis,
                            textHeightBehavior: const TextHeightBehavior(
                              applyHeightToFirstAscent: false,
                              applyHeightToLastDescent: false,
                            ),
                            style: TextStyle(
                              fontFamily: 'NotoNaskhArabic',
                              color: isActive
                                  ? customColors.navActive
                                  : customColors.textPrimary,
                              fontWeight: FontWeight.w400,
                              fontSize: 17.5,
                              height: 1.3,
                              fontFamilyFallback: AppTheme.uiFontFallback,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isMakki
                                        ? mushafColors.ornamentGold
                                        : customColors.navActive)
                                    .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            surah.revelationPlace.labelAr,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isMakki
                                  ? mushafColors.ornamentGold
                                  : customColors.navActive,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${toArabicDigits(surah.versesCount)} آية • الجزء ${toArabicDigits(surah.juzNumber)} • ${surah.nameEn}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: customColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // رقم صفحة البداية في المصحف
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: customColors.chipBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: customColors.divider),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ص',
                      style: TextStyle(
                        fontSize: 10,
                        color: customColors.textMuted,
                      ),
                    ),
                    Text(
                      toArabicDigits(surah.startPage),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: customColors.navActive,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JuzTileCard extends StatelessWidget {
  const _JuzTileCard({
    required this.juz,
    required this.isActive,
    required this.onTap,
  });

  final JuzMetadata juz;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);

    return Material(
      color: isActive ? customColors.pillBg : customColors.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActive
                  ? customColors.navActive
                  : customColors.cardBorder,
            ),
          ),
          child: Row(
            children: [
              _IslamicStarNumberBadge(
                number: juz.number,
                accentColor: mushafColors.ornamentGold,
                textColor: customColors.textPrimary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      juz.nameAr,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: isActive
                            ? customColors.navActive
                            : customColors.textPrimary,
                      ),
                    ),
                    Text(
                      'يبدأ في سورة ${juz.startSurahName}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: customColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'ص ${toArabicDigits(juz.startPage)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: customColors.navActive,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نجمة إسلامية ثمانية هندسية مرسومة بـ CustomPainter لعرض رقم السورة أو الجزء
class _IslamicStarNumberBadge extends StatelessWidget {
  const _IslamicStarNumberBadge({
    required this.number,
    required this.accentColor,
    required this.textColor,
  });

  final int number;
  final Color accentColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 42,
      child: CustomPaint(
        painter: _EightPointStarPainter(color: accentColor),
        child: Center(
          child: Text(
            toArabicDigits(number),
            style: TextStyle(
              color: textColor,
              fontSize: number >= 100 ? 11.5 : 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _EightPointStarPainter extends CustomPainter {
  const _EightPointStarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.36;
    final rect = Rect.fromCenter(center: center, width: r * 2, height: r * 2);

    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = color.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    // مربعان متداخلان بزاوية ٤٥ درجة يكوّنان النجمة الإسلامية الثمانية (الربع)
    canvas.save();
    canvas.translate(center.dx, center.dy);
    final localRect = Rect.fromCenter(
      center: Offset.zero,
      width: rect.width,
      height: rect.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(localRect, const Radius.circular(3)),
      fillPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(localRect, const Radius.circular(3)),
      strokePaint,
    );
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(localRect, const Radius.circular(3)),
      fillPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(localRect, const Radius.circular(3)),
      strokePaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EightPointStarPainter oldDelegate) {
    return color != oldDelegate.color;
  }
}

/// نافذة سريعة لفتح فهرس السور مباشرة من داخل شاشة قراءة المصحف دون مغادرتها
Future<void> showQuickSurahIndexModal({
  required BuildContext context,
  required int currentPage,
  required ValueChanged<int> onSelectPage,
  ValueChanged<SurahMetadata>? onSelectSurah,
  ValueChanged<JuzMetadata>? onSelectJuz,
  ValueChanged<AyahSearchResult>? onSelectAyah,
}) {
  final layout = ResponsiveScope.of(context);
  final responsiveController = ResponsiveScope.controllerOf(context);

  if (layout.screenSize.width >= 720) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ResponsiveScope(
            info: layout,
            controller: responsiveController,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: SurahIndexView(
                currentPage: currentPage,
                isCompactModal: true,
                trailingHeaderActions: [
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
                onSelectPage: (page) {
                  Navigator.of(dialogContext).pop();
                  onSelectPage(page);
                },
                onSelectSurah: onSelectSurah == null
                    ? null
                    : (surah) {
                        Navigator.of(dialogContext).pop();
                        onSelectSurah(surah);
                      },
                onSelectJuz: onSelectJuz == null
                    ? null
                    : (juz) {
                        Navigator.of(dialogContext).pop();
                        onSelectJuz(juz);
                      },
                onSelectAyah: onSelectAyah == null
                    ? null
                    : (result) {
                        Navigator.of(dialogContext).pop();
                        onSelectAyah(result);
                      },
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
        heightFactor: 0.88,
        child: ResponsiveScope(
          info: layout,
          controller: responsiveController,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SurahIndexView(
              currentPage: currentPage,
              isCompactModal: true,
              onSelectPage: (page) {
                Navigator.of(sheetContext).pop();
                onSelectPage(page);
              },
              onSelectSurah: onSelectSurah == null
                  ? null
                  : (surah) {
                      Navigator.of(sheetContext).pop();
                      onSelectSurah(surah);
                    },
              onSelectJuz: onSelectJuz == null
                  ? null
                  : (juz) {
                      Navigator.of(sheetContext).pop();
                      onSelectJuz(juz);
                    },
              onSelectAyah: onSelectAyah == null
                  ? null
                  : (result) {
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
