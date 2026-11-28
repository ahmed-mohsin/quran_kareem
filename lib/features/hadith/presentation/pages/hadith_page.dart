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
import '../../data/hadith_repository.dart';

/// قسم الحديث الشريف: الأربعون النووية كاملة مع النص المشكول وشرح وفوائد كل حديث
class HadithPage extends StatefulWidget {
  const HadithPage({super.key});

  @override
  State<HadithPage> createState() => _HadithPageState();
}

class _HadithPageState extends State<HadithPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _selectedNumber = 1;
  bool _compactShowingDetail = false;

  @override
  void initState() {
    super.initState();
    unawaited(HadithRepository.instance.ensureLoaded());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<HadithItem> _filteredHadiths(HadithRepository repo) {
    final all = repo.nawawiHadiths;
    final query = normalizeArabicForSearch(_searchQuery);
    if (query.isEmpty) return all;

    return all
        .where((item) {
          return normalizeArabicForSearch(item.title).contains(query) ||
              normalizeArabicForSearch(item.ordinal).contains(query) ||
              normalizeArabicForSearch(item.text).contains(query) ||
              normalizeArabicForSearch(item.explanation).contains(query);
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
      listenable: HadithRepository.instance,
      builder: (context, _) {
        final repo = HadithRepository.instance;
        final visibleHadiths = _filteredHadiths(repo);
        final selectedHadith = visibleHadiths.isNotEmpty
            ? visibleHadiths.firstWhere(
                (h) => h.number == _selectedNumber,
                orElse: () => visibleHadiths.first,
              )
            : (repo.nawawiHadiths.isNotEmpty ? repo.nawawiHadiths.first : null);

        final selectedIdx = selectedHadith == null
            ? -1
            : visibleHadiths.indexWhere(
                (h) => h.number == selectedHadith.number,
              );
        final prevHadith = selectedIdx > 0
            ? visibleHadiths[selectedIdx - 1]
            : null;
        final nextHadith =
            (selectedIdx >= 0 && selectedIdx + 1 < visibleHadiths.length)
            ? visibleHadiths[selectedIdx + 1]
            : null;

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
                    // 1. شريط عنوان قسم الحديث الشريف
                    Row(
                      children: [
                        if (!showMasterDetail && _compactShowingDetail)
                          IconButton(
                            key: const ValueKey('hadith_back_to_list_btn'),
                            tooltip: 'رجوع إلى القائمة',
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
                                'الأربعون النووية',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '٤٢ حديثاً من جوامع الكلم • الإمام يحيى بن شرف النووي رحمه الله',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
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

                    // 2. حقل البحث في الأحاديث والشرح
                    if (showMasterDetail || !_compactShowingDetail) ...[
                      TextField(
                        key: const ValueKey('hadith_search_field'),
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() => _searchQuery = value);
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'ابحث في الأربعين النووية أو الشرح...',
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
                      const SizedBox(height: 12),
                    ],

                    // 3. عرض القائمة والقارئ المتجاوب
                    Expanded(
                      child: selectedHadith == null || visibleHadiths.isEmpty
                          ? Center(
                              child: Text(
                                'لا توجد أحاديث مطابقة للبحث.',
                                style: theme.textTheme.bodyLarge,
                              ),
                            )
                          : showMasterDetail
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 310,
                                  child: _HadithIndexList(
                                    hadiths: visibleHadiths,
                                    selectedNumber: selectedHadith.number,
                                    onSelect: (item) {
                                      setState(() {
                                        _selectedNumber = item.number;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: _HadithDetailReader(
                                    hadith: selectedHadith,
                                    previousHadith: prevHadith,
                                    nextHadith: nextHadith,
                                    onSelectHadith: (item) {
                                      setState(() {
                                        _selectedNumber = item.number;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            )
                          : _compactShowingDetail
                          ? _HadithDetailReader(
                              hadith: selectedHadith,
                              previousHadith: prevHadith,
                              nextHadith: nextHadith,
                              onSelectHadith: (item) {
                                setState(() => _selectedNumber = item.number);
                              },
                            )
                          : _HadithIndexList(
                              hadiths: visibleHadiths,
                              selectedNumber: selectedHadith.number,
                              onSelect: (item) {
                                setState(() {
                                  _selectedNumber = item.number;
                                  _compactShowingDetail = true;
                                });
                              },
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

class _HadithIndexList extends StatelessWidget {
  const _HadithIndexList({
    required this.hadiths,
    required this.selectedNumber,
    required this.onSelect,
  });

  final List<HadithItem> hadiths;
  final int selectedNumber;
  final ValueChanged<HadithItem> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView.separated(
      itemCount: hadiths.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = hadiths[index];
        final isSelected = item.number == selectedNumber;

        return Material(
          color: isSelected
              ? colorScheme.primary.withValues(alpha: 0.14)
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: ValueKey('hadith_item_${item.number}'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelect(item),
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
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.surfaceContainerHighest,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      toArabicDigits(item.number),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: isSelected
                            ? colorScheme.onPrimary
                            : colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.ordinal,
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

class _HadithDetailReader extends StatelessWidget {
  const _HadithDetailReader({
    required this.hadith,
    required this.previousHadith,
    required this.nextHadith,
    required this.onSelectHadith,
  });

  final HadithItem hadith;
  final HadithItem? previousHadith;
  final HadithItem? nextHadith;
  final ValueChanged<HadithItem> onSelectHadith;

  Future<void> _copyHadith(BuildContext context) async {
    final content =
        '${hadith.ordinal}: ${hadith.title}\n\n${hadith.text}\n\n${hadith.explanation}';
    await Clipboard.setData(ClipboardData(text: content));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تم نسخ الحديث وشرحه'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final mushafColors = MushafThemeColors.of(context);
    final fontController = FontScaleScope.of(context);
    final quranFont = fontController.quranFont;
    final fontScale = fontController.scale;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. بطاقة رأس الحديث وأزرار السابق / التالي
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: customColors.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: customColors.cardBorder),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('hadith_prev_btn'),
                    tooltip: 'الحديث السابق',
                    visualDensity: VisualDensity.compact,
                    onPressed: previousHadith != null
                        ? () => onSelectHadith(previousHadith!)
                        : null,
                    icon: const Icon(
                      Icons.chevron_right_rounded,
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          hadith.ordinal,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: customColors.navActive,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hadith.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'نسخ الحديث',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copyHadith(context),
                    icon: const Icon(Icons.copy_rounded, size: 19),
                  ),
                  IconButton(
                    key: const ValueKey('hadith_next_btn'),
                    tooltip: 'الحديث التالي',
                    visualDensity: VisualDensity.compact,
                    onPressed: nextHadith != null
                        ? () => onSelectHadith(nextHadith!)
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
          const SizedBox(height: 14),

          // 2. نص الحديث الشريف المشكول
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: mushafColors.paperBackground,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: mushafColors.frameBorder, width: 1.5),
            ),
            child: SelectableText(
              hadith.text,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: quranFont.fontFamily,
                color: mushafColors.verseText,
                fontSize: (19.5 * fontScale * quranFont.sizeMultiplier).clamp(
                  14.5,
                  36.0,
                ),
                height: quranFont.lineHeight,
                fontFamilyFallback: AppTheme.quranFontFallback,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. شرح وفوائد الحديث
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: customColors.cardElevatedBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: customColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 19,
                      color: customColors.navActive,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'شرح وفوائد الحديث',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: customColors.navActive,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SelectableText(
                  hadith.explanation,
                  textDirection: TextDirection.rtl,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: customColors.textPrimary,
                    height: 1.85,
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
