import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/font_scale_controller.dart';
import '../../../../core/theme/mushaf_theme_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../quran/data/sample_mushaf_pages.dart';
import '../../../settings/presentation/widgets/quick_display_sheet.dart';

@immutable
class ZikrCategory {
  const ZikrCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.items,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<ZikrEntry> items;
}

@immutable
class ZikrEntry {
  const ZikrEntry({
    required this.id,
    required this.text,
    required this.virtue,
    required this.targetCount,
  });

  final String id;
  final String text;
  final String virtue;
  final int targetCount;
}

/// شاشة الأذكار اليومية المتجاوبة:
/// - تعرض عموداً واحداً مع شريط تصنيفات أفقي على الموبايل
/// - تعرض شبكة متعددة الأعمدة وتخطيط (Master-Detail) متكيف على التابلت والقابل للطي والماك بوك والويب
class AzkarPage extends StatefulWidget {
  const AzkarPage({super.key});

  @override
  State<AzkarPage> createState() => _AzkarPageState();
}

class _AzkarPageState extends State<AzkarPage> {
  int _selectedCategoryIndex = 0;
  final Map<String, int> _completedCounts = {};

  static const List<ZikrCategory> _categories = [
    ZikrCategory(
      id: 'morning',
      title: 'أذكار الصباح',
      subtitle: 'حفظ وبركة وطمأنينة في مطلع اليوم',
      icon: Icons.wb_twilight_rounded,
      items: [
        ZikrEntry(
          id: 'm1',
          text:
              'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
          virtue: 'مرة واحدة عند الصباح',
          targetCount: 1,
        ),
        ZikrEntry(
          id: 'm2',
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ: عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ.',
          virtue: 'ثلاث مرات صباحاً',
          targetCount: 3,
        ),
        ZikrEntry(
          id: 'm3',
          text: 'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ.',
          virtue: 'لم يضره من الله شيء',
          targetCount: 3,
        ),
        ZikrEntry(
          id: 'm4',
          text: 'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ.',
          virtue: 'من جوامع الدعاء النبوي',
          targetCount: 1,
        ),
      ],
    ),
    ZikrCategory(
      id: 'evening',
      title: 'أذكار المساء',
      subtitle: 'سكينة وحصن للمؤمن عند إقبال الليل',
      icon: Icons.nights_stay_rounded,
      items: [
        ZikrEntry(
          id: 'e1',
          text:
              'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
          virtue: 'مرة واحدة عند المساء',
          targetCount: 1,
        ),
        ZikrEntry(
          id: 'e2',
          text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.',
          virtue: 'ثلاث مرات إذا أمسى',
          targetCount: 3,
        ),
      ],
    ),
    ZikrCategory(
      id: 'prayer',
      title: 'أذكار بعد الصلاة',
      subtitle: 'التسبيح والتهليل دبر الصلوات المفروضة',
      icon: Icons.mosque_rounded,
      items: [
        ZikrEntry(
          id: 'p1',
          text: 'أَسْتَغْفِرُ اللَّهَ (ثَلَاثًا) اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ.',
          virtue: 'عقب السلام من الصلاة',
          targetCount: 1,
        ),
        ZikrEntry(
          id: 'p2',
          text: 'سُبْحَانَ اللَّهِ',
          virtue: 'ثلاثاً وثلاثين دبر كل صلاة',
          targetCount: 33,
        ),
        ZikrEntry(
          id: 'p3',
          text: 'الْحَمْدُ لِلَّهِ',
          virtue: 'ثلاثاً وثلاثين دبر كل صلاة',
          targetCount: 33,
        ),
        ZikrEntry(
          id: 'p4',
          text: 'اللَّهُ أَكْبَرُ',
          virtue: 'ثلاثاً وثلاثين دبر كل صلاة',
          targetCount: 33,
        ),
      ],
    ),
  ];

  void _incrementZikr(ZikrEntry entry) {
    final current = _completedCounts[entry.id] ?? 0;
    if (current >= entry.targetCount) return;
    setState(() {
      _completedCounts[entry.id] = current + 1;
    });
  }

  void _resetCategory(ZikrCategory category) {
    setState(() {
      for (final item in category.items) {
        _completedCounts.remove(item.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final themeController = ThemeScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedCategory = _categories[_selectedCategoryIndex];
    final showMasterDetail = layout.screenSize.width >= 900;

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
                // شريط عنوان الأذكار
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'حصن المسلم والأذكار',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            selectedCategory.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'تصفير عداد القسم الحالي',
                      onPressed: () => _resetCategory(selectedCategory),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    IconButton(
                      tooltip: 'تبديل الثيم (${themeController.mode.labelAr})',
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
                const SizedBox(height: 16),

                // جسم الشاشة المتكيف: Master-Detail للشاشات الواسعة، أو شرائح علوية للشاشات الأصغر
                Expanded(
                  child: showMasterDetail
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 270,
                              child: _CategoriesSideList(
                                categories: _categories,
                                selectedIndex: _selectedCategoryIndex,
                                completedCounts: _completedCounts,
                                onSelect: (i) {
                                  setState(() => _selectedCategoryIndex = i);
                                },
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: _AzkarAdaptiveGrid(
                                category: selectedCategory,
                                columns: layout.gridColumns >= 3 ? 2 : 1,
                                completedCounts: _completedCounts,
                                onTapZikr: _incrementZikr,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: 44,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _categories.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final cat = _categories[index];
                                  return ChoiceChip(
                                    avatar: Icon(cat.icon, size: 18),
                                    label: Text(cat.title),
                                    selected: index == _selectedCategoryIndex,
                                    onSelected: (_) {
                                      setState(
                                        () => _selectedCategoryIndex = index,
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 14),
                            Expanded(
                              child: _AzkarAdaptiveGrid(
                                category: selectedCategory,
                                columns: layout.gridColumns,
                                completedCounts: _completedCounts,
                                onTapZikr: _incrementZikr,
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
  }
}

class _CategoriesSideList extends StatelessWidget {
  const _CategoriesSideList({
    required this.categories,
    required this.selectedIndex,
    required this.completedCounts,
    required this.onSelect,
  });

  final List<ZikrCategory> categories;
  final int selectedIndex;
  final Map<String, int> completedCounts;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListView.separated(
      itemCount: categories.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final category = categories[index];
        final isSelected = index == selectedIndex;
        final doneItems = category.items
            .where((item) => (completedCounts[item.id] ?? 0) >= item.targetCount)
            .length;

        return Material(
          color: isSelected
              ? colorScheme.primary.withValues(alpha: 0.14)
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onSelect(index),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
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
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          '${toArabicDigits(doneItems)} من ${toArabicDigits(category.items.length)} مكتمل',
                          style: TextStyle(
                            fontSize: 12,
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

class _AzkarAdaptiveGrid extends StatelessWidget {
  const _AzkarAdaptiveGrid({
    required this.category,
    required this.columns,
    required this.completedCounts,
    required this.onTapZikr,
  });

  final ZikrCategory category;
  final int columns;
  final Map<String, int> completedCounts;
  final ValueChanged<ZikrEntry> onTapZikr;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return ListView.separated(
        itemCount: category.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final entry = category.items[index];
          return _ZikrInteractiveCard(
            entry: entry,
            currentCount: completedCounts[entry.id] ?? 0,
            onTap: () => onTapZikr(entry),
          );
        },
      );
    }

    // توزيع متجاوب على عمودين أو ثلاثة للشاشات العريضة والأجهزة القابلة للطي
    final rows = (category.items.length / columns).ceil();
    return ListView.separated(
      itemCount: rows,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, rowIndex) {
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: 14),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final itemIndex = rowIndex * columns + col;
                      if (itemIndex >= category.items.length) {
                        return const SizedBox.shrink();
                      }
                      final entry = category.items[itemIndex];
                      return _ZikrInteractiveCard(
                        entry: entry,
                        currentCount: completedCounts[entry.id] ?? 0,
                        onTap: () => onTapZikr(entry),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ZikrInteractiveCard extends StatelessWidget {
  const _ZikrInteractiveCard({
    required this.entry,
    required this.currentCount,
    required this.onTap,
  });

  final ZikrEntry entry;
  final int currentCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                entry.text,
                style: TextStyle(
                  fontFamily: quranFont.fontFamily,
                  color: mushafColors.verseText,
                  fontSize: (19 * fontScale * quranFont.sizeMultiplier).clamp(
                    14.0,
                    40.0,
                  ),
                  height: quranFont.lineHeight,
                  fontFamilyFallback: AppTheme.quranFontFallback,
                ),
              ),
              const SizedBox(height: 16),
              Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      color: completed
                          ? mushafColors.ornamentPrimary
                          : mushafColors.ornamentGold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          entry.virtue,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: completed
                              ? mushafColors.ornamentPrimary.withValues(
                                  alpha: 0.16,
                                )
                              : colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              completed
                                  ? Icons.check_circle_rounded
                                  : Icons.touch_app_rounded,
                              size: 16,
                              color: completed
                                  ? mushafColors.ornamentPrimary
                                  : colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              completed
                                  ? 'اكتمل'
                                  : 'المتبقي ${toArabicDigits(remaining)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                color: completed
                                    ? mushafColors.ornamentPrimary
                                    : colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
