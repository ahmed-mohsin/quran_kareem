import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_colors_extension.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../quran/data/sample_mushaf_pages.dart';
import '../../../quran/data/surah_index_data.dart';
import '../../../settings/presentation/widgets/quick_display_sheet.dart';
import '../../data/azkar_repository.dart';

/// شاشة الأذكار اليومية وكتاب حصن المسلم الكامل (١٣٣ باباً) بقائمة قراءة متسلسلة واضحة
class AzkarPage extends StatefulWidget {
  const AzkarPage({super.key});

  @override
  State<AzkarPage> createState() => _AzkarPageState();
}

class _AzkarPageState extends State<AzkarPage> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, int> _completedCounts = <String, int>{};

  bool _showFullBook = false;
  bool _compactShowingDetail = false;
  String _selectedCategoryId = 'hisn_0';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    unawaited(AzkarRepository.instance.ensureLoaded());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _incrementZikr(ZikrEntry entry) {
    final current = _completedCounts[entry.id] ?? 0;
    if (current >= entry.targetCount) return;
    HapticFeedback.selectionClick();
    setState(() {
      _completedCounts[entry.id] = current + 1;
    });
  }

  void _resetSingleZikr(ZikrEntry entry) {
    if (!_completedCounts.containsKey(entry.id)) return;
    setState(() {
      _completedCounts.remove(entry.id);
    });
  }

  void _resetCategory(ZikrCategory category) {
    setState(() {
      for (final item in category.items) {
        _completedCounts.remove(item.id);
      }
    });
  }

  List<ZikrCategory> _filteredCategories(AzkarRepository repo) {
    final base = _showFullBook ? repo.categories : repo.dailyCategories;
    final query = normalizeArabicForSearch(_searchQuery);
    if (query.isEmpty) return base;

    return base
        .where((cat) {
          if (normalizeArabicForSearch(cat.title).contains(query)) return true;
          return cat.items.any(
            (item) => normalizeArabicForSearch(item.text).contains(query),
          );
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final themeController = ThemeScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final showMasterDetail = layout.screenSize.width >= 900;

    return ListenableBuilder(
      listenable: AzkarRepository.instance,
      builder: (context, _) {
        final repo = AzkarRepository.instance;
        final visibleCategories = _filteredCategories(repo);
        final selectedCategory = visibleCategories.isNotEmpty
            ? visibleCategories.firstWhere(
                (c) => c.id == _selectedCategoryId,
                orElse: () => visibleCategories.first,
              )
            : (repo.categories.isNotEmpty ? repo.categories.first : null);

        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: layout.maxContentWidth),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: layout.horizontalPadding,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. شريط العنوان
                    Row(
                      children: [
                        if (!showMasterDetail &&
                            _showFullBook &&
                            _compactShowingDetail)
                          IconButton(
                            tooltip: 'العودة إلى الأبواب',
                            onPressed: () {
                              setState(() => _compactShowingDetail = false);
                            },
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (!showMasterDetail &&
                                        _showFullBook &&
                                        _compactShowingDetail &&
                                        selectedCategory != null)
                                    ? selectedCategory.title
                                    : 'حصن المسلم والأذكار',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (selectedCategory != null)
                                Text(
                                  selectedCategory.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (selectedCategory != null)
                          IconButton(
                            tooltip: 'تصفير عداد القسم الحالي',
                            onPressed: () => _resetCategory(selectedCategory),
                            icon: const Icon(Icons.refresh_rounded),
                          ),
                        IconButton(
                          tooltip:
                              'تبديل الثيم (${themeController.mode.labelAr})',
                          onPressed: themeController.cycleMode,
                          icon: Icon(themeController.mode.icon),
                        ),
                        IconButton(
                          tooltip: 'إعدادات العرض ومحاكي الشاشات',
                          onPressed: () => showQuickDisplaySheet(context),
                          icon: const Icon(Icons.tune_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 2. التبديل بين الأذكار اليومية وكتاب حصن المسلم الكامل + البحث
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                          ),
                          segments: const [
                            ButtonSegment<bool>(
                              value: false,
                              label: Text(
                                'الأذكار اليومية',
                                key: ValueKey('azkar_mode_daily'),
                              ),
                              icon: Icon(Icons.wb_sunny_outlined, size: 17),
                            ),
                            ButtonSegment<bool>(
                              value: true,
                              label: Text(
                                'كتاب حصن المسلم',
                                key: ValueKey('azkar_mode_book'),
                              ),
                              icon: Icon(Icons.menu_book_rounded, size: 17),
                            ),
                          ],
                          selected: {_showFullBook},
                          onSelectionChanged: (selection) {
                            setState(() {
                              _showFullBook = selection.first;
                              _compactShowingDetail = false;
                              final nextList = _filteredCategories(repo);
                              if (nextList.isNotEmpty) {
                                _selectedCategoryId = nextList.first.id;
                              }
                            });
                          },
                        ),
                        if (_showFullBook || showMasterDetail)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: TextField(
                              key: const ValueKey('azkar_search_field'),
                              controller: _searchController,
                              onChanged: (value) {
                                setState(() => _searchQuery = value);
                              },
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'ابحث في أبواب حصن المسلم...',
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                ),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 3. جسم الشاشة: قائمة قراءة متسلسلة مريحة للعين
                    Expanded(
                      child: selectedCategory == null
                          ? Center(
                              child: Text(
                                'لا توجد نتائج مطابقة للبحث.',
                                style: theme.textTheme.bodyLarge,
                              ),
                            )
                          : showMasterDetail
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 295,
                                  child: _CategoriesSideList(
                                    categories: visibleCategories,
                                    selectedId: selectedCategory.id,
                                    completedCounts: _completedCounts,
                                    onSelect: (cat) {
                                      setState(
                                        () => _selectedCategoryId = cat.id,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: _AzkarReadingList(
                                    category: selectedCategory,
                                    completedCounts: _completedCounts,
                                    onTapZikr: _incrementZikr,
                                    onResetZikr: _resetSingleZikr,
                                    onResetCategory: () =>
                                        _resetCategory(selectedCategory),
                                  ),
                                ),
                              ],
                            )
                          : _showFullBook && !_compactShowingDetail
                          ? _CategoriesSideList(
                              categories: visibleCategories,
                              selectedId: selectedCategory.id,
                              completedCounts: _completedCounts,
                              onSelect: (cat) {
                                setState(() {
                                  _selectedCategoryId = cat.id;
                                  _compactShowingDetail = true;
                                });
                              },
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!_showFullBook) ...[
                                  SizedBox(
                                    height: 44,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: visibleCategories.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(width: 8),
                                      itemBuilder: (context, index) {
                                        final cat = visibleCategories[index];
                                        return ChoiceChip(
                                          avatar: Icon(cat.icon, size: 18),
                                          label: Text(cat.title),
                                          selected:
                                              cat.id == selectedCategory.id,
                                          onSelected: (_) {
                                            setState(() {
                                              _selectedCategoryId = cat.id;
                                            });
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                Expanded(
                                  child: _AzkarReadingList(
                                    category: selectedCategory,
                                    completedCounts: _completedCounts,
                                    onTapZikr: _incrementZikr,
                                    onResetZikr: _resetSingleZikr,
                                    onResetCategory: () =>
                                        _resetCategory(selectedCategory),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategoriesSideList extends StatelessWidget {
  const _CategoriesSideList({
    required this.categories,
    required this.selectedId,
    required this.completedCounts,
    required this.onSelect,
  });

  final List<ZikrCategory> categories;
  final String selectedId;
  final Map<String, int> completedCounts;
  final ValueChanged<ZikrCategory> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListView.separated(
      itemCount: categories.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final category = categories[index];
        final isSelected = category.id == selectedId;
        final doneItems = category.items
            .where(
              (item) => (completedCounts[item.id] ?? 0) >= item.targetCount,
            )
            .length;

        return Material(
          color: isSelected
              ? colorScheme.primary.withValues(alpha: 0.14)
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelect(category),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    category.icon,
                    size: 20,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${toArabicDigits(doneItems)} من ${toArabicDigits(category.items.length)} مكتمل',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colorScheme.onSurfaceVariant,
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
      },
    );
  }
}

/// قائمة قراءة متسلسلة عمودية (عمود واحد مريح في القراءة ومقيد بعرض مثالي على الشاشات الكبيرة)
class _AzkarReadingList extends StatelessWidget {
  const _AzkarReadingList({
    required this.category,
    required this.completedCounts,
    required this.onTapZikr,
    required this.onResetZikr,
    required this.onResetCategory,
  });

  final ZikrCategory category;
  final Map<String, int> completedCounts;
  final ValueChanged<ZikrEntry> onTapZikr;
  final ValueChanged<ZikrEntry> onResetZikr;
  final VoidCallback onResetCategory;

  @override
  Widget build(BuildContext context) {
    final totalCount = category.items.length;
    final doneCount = category.items
        .where((item) => (completedCounts[item.id] ?? 0) >= item.targetCount)
        .length;
    final hasAnyProgress = category.items.any(
      (item) => (completedCounts[item.id] ?? 0) > 0,
    );

    return ListView.separated(
      key: ValueKey('azkar_reading_list_${category.id}'),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: totalCount + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _CenteredListWidth(
            child: _CategoryProgressBanner(
              category: category,
              doneCount: doneCount,
              totalCount: totalCount,
              hasAnyProgress: hasAnyProgress,
              onReset: onResetCategory,
            ),
          );
        }

        final itemIndex = index - 1;
        final entry = category.items[itemIndex];
        return _CenteredListWidth(
          child: _ZikrInteractiveCard(
            entry: entry,
            index: itemIndex,
            total: totalCount,
            currentCount: completedCounts[entry.id] ?? 0,
            onTap: () => onTapZikr(entry),
            onReset: () => onResetZikr(entry),
          ),
        );
      },
    );
  }
}

class _CenteredListWidth extends StatelessWidget {
  const _CenteredListWidth({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: child,
      ),
    );
  }
}

class _CategoryProgressBanner extends StatelessWidget {
  const _CategoryProgressBanner({
    required this.category,
    required this.doneCount,
    required this.totalCount,
    required this.hasAnyProgress,
    required this.onReset,
  });

  final ZikrCategory category;
  final int doneCount;
  final int totalCount;
  final bool hasAnyProgress;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final theme = Theme.of(context);
    final progress = totalCount > 0
        ? (doneCount / totalCount).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: customColors.cardElevatedBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: customColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: customColors.pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  category.icon,
                  size: 19,
                  color: customColors.navActive,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'تم إنجاز ${toArabicDigits(doneCount)} من ${toArabicDigits(totalCount)} ذكراً',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: customColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasAnyProgress)
                TextButton.icon(
                  onPressed: onReset,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('إعادة'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: customColors.cardBorder.withValues(alpha: 0.5),
              color: doneCount == totalCount && totalCount > 0
                  ? mushafColors.ornamentPrimary
                  : customColors.navActive,
            ),
          ),
        ],
      ),
    );
  }
}

class _ZikrInteractiveCard extends StatelessWidget {
  const _ZikrInteractiveCard({
    required this.entry,
    required this.index,
    required this.total,
    required this.currentCount,
    required this.onTap,
    required this.onReset,
  });

  final ZikrEntry entry;
  final int index;
  final int total;
  final int currentCount;
  final VoidCallback onTap;
  final VoidCallback onReset;

  Future<void> _copyZikr(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: entry.text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تم نسخ الذكر'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _repeatLabel(int targetCount) {
    if (targetCount == 1) return 'مرة واحدة';
    if (targetCount == 2) return 'مرتان';
    if (targetCount <= 10) return '${toArabicDigits(targetCount)} مرات';
    return '${toArabicDigits(targetCount)} مرة';
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final fontController = FontScaleScope.of(context);
    final fontScale = fontController.scale;
    final quranFont = fontController.quranFont;
    final colorScheme = Theme.of(context).colorScheme;
    final remaining = (entry.targetCount - currentCount).clamp(
      0,
      entry.targetCount,
    );
    final completed = remaining == 0;
    final progress = entry.targetCount > 0
        ? (currentCount / entry.targetCount).clamp(0.0, 1.0)
        : 1.0;

    return Material(
      color: mushafColors.paperBackground,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: completed
                  ? mushafColors.ornamentPrimary.withValues(alpha: 0.7)
                  : mushafColors.frameBorder,
              width: completed ? 1.6 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. شريط علوي للترتيب والتكرار والإجراءات
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: customColors.pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${toArabicDigits(index + 1)} / ${toArabicDigits(total)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: customColors.navActive,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: mushafColors.paperSecondaryBackground,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: mushafColors.frameBorder.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      _repeatLabel(entry.targetCount),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        color: customColors.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (currentCount > 0)
                    IconButton(
                      tooltip: 'إعادة عد هذا الذكر',
                      visualDensity: VisualDensity.compact,
                      onPressed: onReset,
                      icon: Icon(
                        Icons.replay_rounded,
                        size: 18,
                        color: customColors.textMuted,
                      ),
                    ),
                  IconButton(
                    tooltip: 'نسخ الذكر',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copyZikr(context),
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: customColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2. نص الذكر بتباين مريح
              Text(
                entry.text,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: quranFont.fontFamily,
                  color: completed
                      ? mushafColors.verseText.withValues(alpha: 0.72)
                      : mushafColors.verseText,
                  fontSize: (18.5 * fontScale * quranFont.sizeMultiplier).clamp(
                    15.0,
                    32.0,
                  ),
                  height: quranFont.lineHeight,
                  fontFamilyFallback: AppTheme.quranFontFallback,
                ),
              ),

              // 3. فضل الذكر / التخريج الكامل
              if (entry.reference.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: mushafColors.paperSecondaryBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    entry.reference,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.55,
                      color: customColors.textSecondary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // 4. شريط التقدم وشارة العداد التفاعلي
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        color: completed
                            ? mushafColors.ornamentPrimary
                            : mushafColors.ornamentGold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: completed
                          ? mushafColors.ornamentPrimary.withValues(alpha: 0.16)
                          : customColors.pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          completed
                              ? Icons.check_circle_rounded
                              : Icons.touch_app_rounded,
                          size: 15,
                          color: completed
                              ? mushafColors.ornamentPrimary
                              : customColors.navActive,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          completed
                              ? 'اكتمل'
                              : '${toArabicDigits(currentCount)} / ${toArabicDigits(entry.targetCount)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: completed
                                ? mushafColors.ornamentPrimary
                                : customColors.navActive,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
