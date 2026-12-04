import 'package:flutter/material.dart';

import '../../../../core/responsive/responsive_scope.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../settings/presentation/widgets/quick_display_sheet.dart';
import '../controllers/quran_reader_controller.dart';
import '../widgets/surah_index_view.dart';

/// شاشة الفهرس الكاملة (السور الـ ١١٤ والأجزاء الـ ٣٠) المتكيفة مع كافة الشاشات
class SurahIndexPage extends StatelessWidget {
  const SurahIndexPage({
    super.key,
    required this.readerController,
    required this.onOpenMushafReader,
  });

  final QuranReaderController readerController;
  final VoidCallback onOpenMushafReader;

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final themeController = ThemeScope.of(context);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: layout.maxContentWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: layout.horizontalPadding,
              vertical: 14,
            ),
            child: ListenableBuilder(
              listenable: readerController,
              builder: (context, _) {
                return SurahIndexView(
                  currentPage: readerController.currentPage,
                  trailingHeaderActions: [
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
                  onSelectPage: (page) {
                    readerController.goToPage(page);
                    onOpenMushafReader();
                  },
                  onSelectSurah: (surah) {
                    readerController.goToSurah(surah);
                    onOpenMushafReader();
                  },
                  onSelectJuz: (juz) {
                    readerController.goToJuz(juz);
                    onOpenMushafReader();
                  },
                  onSelectAyah: (result) {
                    readerController.goToAyah(
                      pageNumber: result.pageNumber,
                      surahNumber: result.surahNumber,
                      ayahNumber: result.ayah.number,
                    );
                    onOpenMushafReader();
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
