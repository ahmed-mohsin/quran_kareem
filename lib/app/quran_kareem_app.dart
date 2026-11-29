import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/responsive/adaptive_scaffold.dart';
import '../core/responsive/responsive_scope.dart';
import '../core/storage/user_settings_storage.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/font_scale_controller.dart';
import '../core/theme/theme_controller.dart';
import '../features/azkar/data/azkar_repository.dart';
import '../features/azkar/presentation/pages/azkar_page.dart';
import '../features/hadith/data/hadith_repository.dart';
import '../features/hadith/presentation/pages/hadith_page.dart';
import '../features/quran/audio/audio_offline_manager.dart';
import '../features/quran/audio/quran_audio_controller.dart';
import '../features/quran/data/quran_repository.dart';
import '../features/quran/data/tafsir_offline_manager.dart';
import '../features/quran/presentation/controllers/quran_reader_controller.dart';
import '../features/quran/presentation/pages/quran_reader_page.dart';
import '../features/quran/presentation/pages/surah_index_page.dart';
import '../features/settings/presentation/widgets/quick_display_sheet.dart';

/// سلوك تمرير موحد يدعم اللمس، الماوس، التراك باد (MacBook)، والقلم الإلكتروني (Web & Desktop & Tablet)
class AdaptiveScrollBehavior extends MaterialScrollBehavior {
  const AdaptiveScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}

/// الجذر الرئيسي لتطبيق القرآن الكريم والأذكار
class QuranKareemApp extends StatefulWidget {
  const QuranKareemApp({super.key});

  @override
  State<QuranKareemApp> createState() => _QuranKareemAppState();
}

class _QuranKareemAppState extends State<QuranKareemApp> {
  final ThemeController _themeController = ThemeController();
  final ResponsiveController _responsiveController = ResponsiveController();
  final FontScaleController _fontScaleController = FontScaleController();

  @override
  void initState() {
    super.initState();
    unawaited(QuranRepository.instance.ensureLoaded());
    unawaited(AzkarRepository.instance.ensureLoaded());
    unawaited(HadithRepository.instance.ensureLoaded());
    unawaited(TafsirOfflineManager.instance.init());
    QuranAudioController.instance.syncFromStorage();
    unawaited(
      AudioOfflineManager.instance.init(
        initialReciterId: UserSettingsStorage.instance.audioReciterId,
      ),
    );
  }

  @override
  void dispose() {
    _themeController.dispose();
    _responsiveController.dispose();
    _fontScaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: FontScaleScope(
        controller: _fontScaleController,
        child: ListenableBuilder(
          listenable: _themeController,
          builder: (context, _) {
            return MaterialApp(
              title: 'مؤمن',
              debugShowCheckedModeBanner: false,
              scrollBehavior: const AdaptiveScrollBehavior(),
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.build(_themeController.mode),
              themeAnimationDuration: const Duration(milliseconds: 280),
              themeAnimationCurve: Curves.easeOutCubic,
              builder: (context, child) {
                return ResponsiveViewportBuilder(
                  controller: _responsiveController,
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: const MainHomeShell(),
            );
          },
        ),
      ),
    );
  }
}

/// الغلاف الرئيسي الذي يجمع أقسام التطبيق داخل الهيكل المتجاوب
class MainHomeShell extends StatefulWidget {
  const MainHomeShell({super.key});

  @override
  State<MainHomeShell> createState() => _MainHomeShellState();
}

class _MainHomeShellState extends State<MainHomeShell> {
  final QuranReaderController _quranReaderController = QuranReaderController();
  int _selectedIndex = 0;

  @override
  void dispose() {
    _quranReaderController.dispose();
    super.dispose();
  }

  static const List<AppDestination> _destinations = [
    AppDestination(
      label: 'المصحف',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    AppDestination(
      label: 'الفهرس',
      icon: Icons.format_list_bulleted_rounded,
      selectedIcon: Icons.list_alt_rounded,
    ),
    AppDestination(
      label: 'الأذكار',
      icon: Icons.favorite_border_rounded,
      selectedIcon: Icons.favorite_rounded,
    ),
    AppDestination(
      label: 'الحديث',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AdaptiveAppShell(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() => _selectedIndex = index);
      },
      destinations: _destinations,
      sidebarFooter: OutlinedButton.icon(
        onPressed: () => showQuickDisplaySheet(context),
        icon: const Icon(Icons.devices_fold_rounded, size: 18),
        label: const Text('معاينة الشاشات'),
      ),
      compactRailFooter: Builder(
        builder: (context) => IconButton.outlined(
          tooltip: 'معاينة الشاشات',
          onPressed: () => showQuickDisplaySheet(context),
          icon: const Icon(Icons.devices_fold_rounded, size: 20),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          QuranReaderPage(readerController: _quranReaderController),
          SurahIndexPage(
            readerController: _quranReaderController,
            onOpenMushafReader: () {
              setState(() => _selectedIndex = 0);
            },
          ),
          const AzkarPage(),
          const HadithPage(),
        ],
      ),
    );
  }
}
