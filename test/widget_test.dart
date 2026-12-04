import 'dart:ui'
    show
        DisplayFeature,
        DisplayFeatureState,
        DisplayFeatureType,
        PointerDeviceKind;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_kareem/app/quran_kareem_app.dart';
import 'package:quran_kareem/core/responsive/responsive_scope.dart';
import 'package:quran_kareem/core/responsive/screen_type.dart';
import 'package:quran_kareem/core/storage/user_settings_storage.dart';
import 'package:quran_kareem/core/utils/hijri_date.dart';
import 'package:quran_kareem/core/utils/share_service.dart';
import 'package:quran_kareem/core/theme/app_colors_extension.dart';
import 'package:quran_kareem/core/theme/app_theme_mode.dart';
import 'package:quran_kareem/core/theme/font_scale_controller.dart';
import 'package:quran_kareem/core/theme/mushaf_theme_colors.dart';
import 'package:quran_kareem/core/theme/quran_font_family.dart';
import 'package:quran_kareem/core/theme/theme_controller.dart';
import 'package:quran_kareem/core/widgets/page_flip/mushaf_book_view.dart';
import 'package:quran_kareem/features/azkar/data/azkar_repository.dart';
import 'package:quran_kareem/features/hadith/data/hadith_repository.dart';
import 'package:quran_kareem/features/quran/audio/audio_offline_manager.dart';
import 'package:quran_kareem/features/quran/audio/audio_offline_store.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_controller.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_engine.dart';
import 'package:quran_kareem/features/quran/data/quran_api_service.dart';
import 'package:quran_kareem/features/quran/data/quran_repository.dart';
import 'package:quran_kareem/features/quran/data/tafsir_offline_manager.dart';
import 'package:quran_kareem/features/quran/data/tafsir_offline_store.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await UserSettingsStorage.instance.resetForTesting();
    await TafsirOfflineManager.instance.resetForTesting(
      store: InMemoryTafsirOfflineStore(),
    );
    await AudioOfflineManager.instance.resetForTesting(
      store: InMemoryAudioOfflineStore(),
      httpClient: MockClient((_) async => http.Response('', 404)),
    );
    await QuranAudioController.instance.resetForTesting(
      engine: FakeQuranAudioEngine(),
    );
  });

  testWidgets(
    'Mobile screen shows single Mushaf page, flips page horizontally, zooms font diagonally, and opens horizontal Ayah menu on tap',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.textContaining('صفحة ١ • صفحة واحدة'), findsOneWidget);
      expect(find.text('سورة الفاتحة'), findsWidgets);
      expect(find.text('سورة البقرة'), findsNothing);

      // 1. الضغط على الآية يفتح القائمة العرضية العائمة بخيارات (حفظ، علامة، قراءة، تفسير، نسخ)
      final fatihaFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.textSpan != null &&
            w.textSpan!.toPlainText().contains('ٱلۡحَمۡدُ'),
      );
      final fatihaRect = tester.getRect(fatihaFinder);
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ayah_action_popover')), findsOneWidget);
      expect(find.byKey(const ValueKey('ayah_action_hifz')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ayah_action_bookmark')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('ayah_action_play')), findsOneWidget);
      expect(find.byKey(const ValueKey('ayah_action_tafsir')), findsOneWidget);
      expect(find.byKey(const ValueKey('ayah_action_copy')), findsOneWidget);
      expect(find.byKey(const ValueKey('ayah_action_share')), findsOneWidget);

      // تجربة زر "علامة" ثم "تفسير"
      await tester.tap(find.byKey(const ValueKey('ayah_action_bookmark')));
      await tester.pump(const Duration(milliseconds: 1200));

      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ayah_action_tafsir')));
      await tester.pumpAndSettle();

      // التحقق من وجود جميع تبويبات التفاسير الـ ١٢ والانتقال إلى تبويب للأطفال ثم الشعراوي
      for (final source in TafsirSource.values) {
        expect(
          find.byKey(ValueKey('tafsir_tab_${source.name}')),
          findsOneWidget,
        );
      }

      await tester.ensureVisible(find.byKey(const ValueKey('tafsir_tab_kids')));
      await tester.tap(find.byKey(const ValueKey('tafsir_tab_kids')));
      await tester.pumpAndSettle();
      expect(find.text('التفسير المبسط للأطفال والناشئة'), findsOneWidget);
      expect(find.textContaining('ماذا أتعلم؟'), findsOneWidget);

      // التحقق من أزرار التنقل بين الآيات (يمين = السابقة، يسار = التالية) داخل شاشة التفسير
      final prevAyahFinder = find.byKey(const ValueKey('tafsir_prev_ayah_btn'));
      final nextAyahFinder = find.byKey(const ValueKey('tafsir_next_ayah_btn'));
      expect(prevAyahFinder, findsOneWidget);
      expect(nextAyahFinder, findsOneWidget);

      await tester.tap(nextAyahFinder);
      await tester.pumpAndSettle();
      expect(find.text('التفسير • سورة الفاتحة (٢)'), findsOneWidget);
      expect(find.textContaining('ماذا أتعلم؟'), findsOneWidget);

      await tester.tap(prevAyahFinder);
      await tester.pumpAndSettle();
      expect(find.text('التفسير • سورة الفاتحة (١)'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('tafsir_tab_shaarawy')),
      );

      await tester.ensureVisible(find.byKey(const ValueKey('tafsir_tab_kids')));
      await tester.tap(find.byKey(const ValueKey('tafsir_tab_kids')));
      await tester.pumpAndSettle();
      expect(find.text('التفسير المبسط للأطفال والناشئة'), findsOneWidget);
      expect(find.textContaining('ماذا أتعلم؟'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('tafsir_tab_shaarawy')),
      );
      await tester.tap(find.byKey(const ValueKey('tafsir_tab_shaarawy')));
      await tester.pumpAndSettle();
      expect(find.text('خواطر وتفسير الشيخ الشعراوي'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // 2. سحب أفقي من اليسار لليمين -> تقليب ثلاثي الأبعاد للصفحة الثانية
      await tester.drag(fatihaFinder, const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ٢ • صفحة واحدة'), findsOneWidget);
      expect(find.text('سورة البقرة'), findsWidgets);

      // 3. سحب من نص الشاشة لبرا بالوراب (قطرياً) -> تكبير حجم الخط على شاشة اللمس
      final fontController = FontScaleScope.of(
        tester.element(find.byType(MushafBookView)),
      );
      expect(fontController.scale, 1.0);

      final center = tester.getCenter(find.byType(MushafBookView));
      await tester.timedDragFrom(
        center,
        const Offset(110, 110),
        const Duration(milliseconds: 220),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(fontController.scale, greaterThan(1.15));
    },
  );

  testWidgets(
    'Foldable device with vertical hinge shows two Mushaf pages side-by-side',
    (tester) async {
      tester.view.physicalSize = const Size(768, 840);
      tester.view.devicePixelRatio = 1.0;
      tester.view.displayFeatures = const [
        DisplayFeature(
          bounds: Rect.fromLTWH(376, 0, 16, 840),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ];
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // الشريط الجانبي على اليمين (جهة البداية في RTL) بدلاً من الشريط السفلي
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsOneWidget);
      final railRect = tester.getRect(find.byType(NavigationRail));
      expect(railRect.right, 768);

      expect(
        find.textContaining('صفحة ١ - ٢ • صفحتان متقابلتان'),
        findsOneWidget,
      );
      expect(find.text('سورة الفاتحة'), findsWidgets);
      expect(find.text('سورة البقرة'), findsWidgets);
    },
  );

  testWidgets(
    'MacBook / Wide Web supports Surah Index, +- & mouse scroll font zoom, floating sub-icons, and 5 unified themes (including Midnight, Chromatic, Mono)',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      expect(
        find.text('ماك بوك / ويب عريض • صفحتان متقابلتان'),
        findsOneWidget,
      );

      // 1. تجربة (+ / -) وعجلة الماوس لتغيير حجم الخط
      final fontController = FontScaleScope.of(
        tester.element(find.byType(MushafBookView)),
      );
      await tester.tap(find.byKey(const ValueKey('font_increase_btn')));
      await tester.pump();
      expect(fontController.scale, closeTo(1.08, 0.01));

      final bookCenter = tester.getCenter(find.byType(MushafBookView));
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(bookCenter));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -120)));
      await tester.pump(const Duration(seconds: 2));
      expect(fontController.scale, closeTo(1.13, 0.01));

      // 2. الضغط على أيقونة في الشريط السفلي -> ظهور مجموعة الأيقونات الفرعية فوقها
      await tester.tap(find.byKey(const ValueKey('action_group_study')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.translate_rounded), findsOneWidget);

      // فتح مجموعة الثيمات الخمسة الموحدة واختيار ثيم Mono
      await tester.tap(find.byKey(const ValueKey('action_group_themes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ثيم Mono'));
      await tester.pumpAndSettle();

      final themeController = ThemeScope.of(
        tester.element(find.byType(Scaffold)),
      );
      expect(themeController.mode, AppThemeMode.mono);
      expect(
        Theme.of(
          tester.element(find.byType(Scaffold)),
        ).extension<MushafThemeColors>()?.paperBackground,
        const Color(0xFFF4F4F0),
      );

      // 3. التحقق من التبديل لوضع ميدنايت (Midnight Navy) ثم وضع المدينة (الأخضر النبوي)
      themeController.setMode(AppThemeMode.midnight);
      await tester.pumpAndSettle();

      final midnightTheme = Theme.of(tester.element(find.byType(Scaffold)));
      expect(midnightTheme.scaffoldBackgroundColor, const Color(0xFF0A0F1F));
      expect(
        midnightTheme.extension<AppCustomColors>()?.navActive,
        const Color(0xFF00D4FF),
      );
      expect(
        midnightTheme.extension<MushafThemeColors>()?.paperBackground,
        const Color(0xFF12192E),
      );

      themeController.setMode(AppThemeMode.madinah);
      await tester.pumpAndSettle();

      final madinahTheme = Theme.of(tester.element(find.byType(Scaffold)));
      expect(madinahTheme.scaffoldBackgroundColor, const Color(0xFFE6F0EC));
      expect(
        madinahTheme.extension<MushafThemeColors>()?.paperBackground,
        const Color(0xFFFFFDF6),
      );

      // التحقق من أيقونة إنهاء وضع ملء الشاشة عند تفعيل القراءة الغامرة
      await tester.tap(find.byIcon(Icons.fullscreen_rounded));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('exit_fullscreen_btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exit_fullscreen_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('exit_fullscreen_btn')), findsNothing);

      // 4. الانتقال إلى فهرس السور، البحث عن "كهف" والانتقال لصفحة ٢٩٣
      await tester.tap(find.text('الفهرس'));
      await tester.pumpAndSettle();
      expect(find.text('فهرس القرآن الكريم'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'كهف');
      await tester.pumpAndSettle();
      expect(find.text('سورة الكهف'), findsOneWidget);

      await tester.tap(find.text('سورة الكهف'));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ٢٩٣ - ٢٩٤'), findsOneWidget);
    },
  );

  testWidgets(
    'Landscape phone, Tablet portrait, and unified 5-theme Quick Display Simulator work without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);

      tester.view.physicalSize = const Size(768, 1024);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('إعدادات العرض والتجاوب'), findsOneWidget);
      expect(find.text('المظهر والثيم'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('quick_display_wide_layout')),
        findsOneWidget,
      );

      // التأكد من عدم وجود قسم منفصل للتأثيرات وأن Chromatic موجود ضمن الثيمات الموحدة
      expect(find.textContaining('OnePlus Reading Effect'), findsNothing);
      expect(
        find.byKey(const ValueKey('theme_option_madinah')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('theme_option_chromatic')));
      await tester.pumpAndSettle();

      // التأكد من وجود قسم خطوط المصحف الستة وتغيير الخط إلى الأميري القرآني
      expect(find.text('خط المصحف الشريف'), findsOneWidget);
      for (final font in QuranFontFamily.values) {
        expect(find.byKey(ValueKey('quran_font_${font.name}')), findsOneWidget);
      }
      await tester.ensureVisible(
        find.byKey(const ValueKey('quran_font_amiriQuran')),
      );
      await tester.tap(find.byKey(const ValueKey('quran_font_amiriQuran')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('قابل للطي مفتوح (مفصلة + صفحتان)'));
      await tester.tap(find.text('قابل للطي مفتوح (مفصلة + صفحتان)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // التحقق من تمدد نافذة الإعدادات بعرض متجاوب (> 700px) على شاشة MacBook العريضة 1280x800
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Dialog)).width, greaterThan(700));
      expect(
        find.byKey(const ValueKey('quick_display_wide_layout')),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.textContaining('صفحتان متقابلتان'), findsOneWidget);
      final fontController = FontScaleScope.of(
        tester.element(find.byType(MushafBookView)),
      );
      expect(fontController.quranFont, QuranFontFamily.amiriQuran);

      final verseText = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan != null &&
              w.textSpan!.toPlainText().contains('ٱلۡحَمۡدُ'),
        ),
      );
      expect(verseText.textSpan?.style?.fontFamily, 'AmiriQuran');
    },
  );

  testWidgets(
    'Full 604-page QuranRepository from fawazahmed0/quran-api renders Page 293 (Al-Kahf) and multi-Surah Page 604 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      expect(QuranRepository.instance.isLoaded, isTrue);
      expect(QuranRepository.instance.loadedPagesCount, 604);

      final page293 = QuranRepository.instance.getPage(293);
      expect(page293.sections.length, 2);
      expect(page293.sections.first.surahName, 'سورة الإسراء');
      expect(page293.sections.last.surahName, 'سورة الكهف');
      expect(
        page293.sections.last.verses.first.text,
        contains('أَنزَلَ عَلَىٰ عَبۡدِهِ'),
      );

      final page604 = QuranRepository.instance.getPage(604);
      expect(page604.sections.length, 3);
      expect(page604.sections.map((s) => s.surahName).toList(), [
        'سورة الإخلاص',
        'سورة الفلق',
        'سورة الناس',
      ]);

      // التحقق من عرض صفحة ٦٠٤ ذات السور الثلاثة على شاشة الموبايل دون أي Overflow
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      final slider = find.byType(Slider);
      final sliderWidget = tester.widget<Slider>(slider);
      sliderWidget.onChanged!(604);
      await tester.pumpAndSettle();

      expect(find.text('سورة الإخلاص'), findsOneWidget);
      expect(find.text('سورة الفلق'), findsOneWidget);
      expect(find.text('سورة الناس'), findsOneWidget);
    },
  );

  test(
    'QuranApiService.cleanTafsirHtml cleans HTML tags and entities cleanly',
    () {
      const raw =
          'قوله: <span class="book-ayah text-primary">&laquo;الله&raquo;</span><br />&nbsp;تفسير &amp; بيان.';
      expect(
        QuranApiService.cleanTafsirHtml(raw),
        'قوله: «الله»\n تفسير & بيان.',
      );
    },
  );

  testWidgets(
    'Persists user theme, font family, font scale, spread layout, bookmarks, and last page across app restarts',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(MushafBookView));
      ThemeScope.of(ctx).setMode(AppThemeMode.midnight);
      FontScaleScope.of(
        ctx,
      ).setQuranFont(QuranFontFamily.alMushafShamarlyStyle);
      FontScaleScope.of(ctx).increase();
      FontScaleScope.of(ctx).increase();
      final expectedScale = FontScaleScope.of(ctx).scale;
      ResponsiveScope.controllerOf(
        ctx,
      ).setSpreadPreference(SpreadPreference.forceSingle);

      // إضافة علامة مرجعية ثم الانتقال إلى الصفحة ٥
      final fatihaFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.textSpan != null &&
            w.textSpan!.toPlainText().contains('ٱلۡحَمۡدُ'),
      );
      final fatihaRect = tester.getRect(fatihaFinder);
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ayah_action_bookmark')));
      await tester.pump(const Duration(milliseconds: 1200));

      final sliderWidget = tester.widget<Slider>(find.byType(Slider));
      sliderWidget.onChanged!(5);
      await tester.pumpAndSettle();

      // محاكاة إعادة تشغيل التطبيق وقراءة الإعدادات المحفوظة من التخزين المحلي
      await tester.runAsync(() => UserSettingsStorage.instance.init());
      await tester.pumpWidget(QuranKareemApp(key: UniqueKey()));
      await tester.pumpAndSettle();

      final restartedCtx = tester.element(find.byType(MushafBookView));
      expect(ThemeScope.of(restartedCtx).mode, AppThemeMode.midnight);
      expect(
        FontScaleScope.of(restartedCtx).quranFont,
        QuranFontFamily.alMushafShamarlyStyle,
      );
      expect(
        FontScaleScope.of(restartedCtx).scale,
        closeTo(expectedScale, 0.001),
      );
      expect(
        ResponsiveScope.controllerOf(restartedCtx).spreadPreference,
        SpreadPreference.forceSingle,
      );
      expect(find.textContaining('صفحة ٥'), findsOneWidget);
      expect(UserSettingsStorage.instance.bookmarkedAyahs, isNotEmpty);
    },
  );

  testWidgets(
    'Loads full Hisn al-Muslim (133 chapters) and Al-Nawawi 40 Hadiths across Azkar and Hadith tabs without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(
        () => AzkarRepository.instance.ensureLoaded(force: true),
      );
      await tester.runAsync(
        () => HadithRepository.instance.ensureLoaded(force: true),
      );

      expect(AzkarRepository.instance.isLoaded, isTrue);
      expect(AzkarRepository.instance.categories.length, 133);
      expect(AzkarRepository.instance.categories[0].items.length, 24);
      expect(AzkarRepository.instance.categories[1].items.length, 22);

      expect(HadithRepository.instance.isLoaded, isTrue);
      expect(HadithRepository.instance.nawawiHadiths.length, 42);
      for (final item in HadithRepository.instance.nawawiHadiths) {
        expect(item.text.trim(), isNotEmpty);
        expect(item.explanation.trim(), isNotEmpty);
      }

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // 1. فتح قسم الأذكار والتحقق من الصباح والمساء وكتاب حصن المسلم
      await tester.tap(find.text('الأذكار'));
      await tester.pumpAndSettle();
      expect(find.text('حصن المسلم والأذكار'), findsOneWidget);
      expect(find.text('أَذْكَارُ الصَّبَاحِ'), findsWidgets);
      expect(find.text('أَذْكَارُ المَسَاءِ'), findsWidgets);
      expect(
        find.byKey(const ValueKey('azkar_reading_list_hisn_0')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('azkar_mode_book')));
      await tester.pumpAndSettle();
      expect(find.textContaining('أَذْكَارُ الِاسْتِيقَاظِ'), findsOneWidget);

      // 2. فتح قسم الحديث (الأربعون النووية) على سطح المكتب والتحقق من التنقل
      await tester.tap(find.text('الحديث'));
      await tester.pumpAndSettle();
      expect(find.text('الأربعون النووية'), findsOneWidget);
      expect(find.text('إنما الأعمال بالنيات'), findsWidgets);
      expect(find.text('شرح وفوائد الحديث'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('hadith_next_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text('مراتب الدين (الإسلام والإيمان والإحسان)'),
        findsWidgets,
      );

      // 3. التحقق على شاشة الموبايل (390x844) من عمل قائمة الأحاديث ثم القراءة دون Overflow
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hadith_item_1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('hadith_back_to_list_btn')),
        findsOneWidget,
      );
      expect(find.text('شرح وفوائد الحديث'), findsOneWidget);
      expect(find.byKey(const ValueKey('compact_hijri_bar')), findsOneWidget);
    },
  );

  testWidgets(
    'HijriDate computes accurate Arabic Hijri month/day and displays in main menu without overflow',
    (tester) async {
      final r1 = HijriDate.fromGregorian(DateTime(2025, 3, 1));
      expect('${r1.day} ${r1.monthNameAr} ${r1.year}', '1 رمضان 1446');

      final r2 = HijriDate.fromGregorian(DateTime(2026, 2, 18));
      expect('${r2.day} ${r2.monthNameAr} ${r2.year}', '1 رمضان 1447');

      final r3 = HijriDate.fromGregorian(DateTime(2026, 3, 20));
      expect('${r3.day} ${r3.monthNameAr} ${r3.year}', '1 شوال 1447');

      final r4 = HijriDate.fromGregorian(DateTime(2026, 5, 27));
      expect('${r4.day} ${r4.monthNameAr} ${r4.year}', '10 ذو الحجة 1447');

      final shifted = HijriDate.fromGregorian(
        DateTime(2026, 2, 18),
        dayOffset: 1,
      );
      expect(shifted.day, 2);
      expect(shifted.monthNameAr, 'رمضان');

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('main_menu_hijri_card')),
        findsOneWidget,
      );
      expect(find.textContaining('هـ'), findsWidgets);
    },
  );

  testWidgets(
    'Offers optional per-Tafsir offline download prompt, loads saved offline books immediately, and supports deletion',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // فتح تفسير أول آية في الفاتحة
      final fatihaFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.textSpan != null &&
            w.textSpan!.toPlainText().contains('ٱلۡحَمۡدُ'),
      );
      final fatihaRect = tester.getRect(fatihaFinder);
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ayah_action_tafsir')));
      await tester.pumpAndSettle();

      // 1. ظهور خيار التحميل الأوفلاين وإمكانية اختيار "أونلاين فقط"
      expect(
        find.byKey(const ValueKey('tafsir_download_banner_muyassar')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('tafsir_download_btn_muyassar')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('tafsir_dismiss_prompt_muyassar')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('tafsir_download_banner_muyassar')),
        findsNothing,
      );

      // 2. محاكاة تحميل وحفظ التفسير الميسر محلياً والتحقق من القراءة الفورية أوفلاين ثم الحذف
      QuranApiService.instance.clearMemoryCacheFor(TafsirSource.muyassar);
      await tester.runAsync(
        () => TafsirOfflineManager.instance.saveBookForTesting(
          TafsirSource.muyassar,
          const {'1:1': 'تفسير الميسر المحفوظ محلياً للبسملة.'},
        ),
      );
      await tester.pumpAndSettle();

      expect(
        TafsirOfflineManager.instance.isDownloaded(TafsirSource.muyassar),
        isTrue,
      );
      expect(find.text('متاح بدون إنترنت'), findsOneWidget);
      final offlineFetched = await tester.runAsync(
        () => QuranApiService.instance.fetchTafsir(
          source: TafsirSource.muyassar,
          surahNumber: 1,
          ayahNumber: 1,
        ),
      );
      expect(offlineFetched, 'تفسير الميسر المحفوظ محلياً للبسملة.');

      await tester.tap(
        find.byKey(const ValueKey('tafsir_delete_offline_muyassar')),
      );
      await tester.pumpAndSettle();
      expect(
        TafsirOfflineManager.instance.isDownloaded(TafsirSource.muyassar),
        isFalse,
      );
    },
  );

  test(
    'Silently downloads lightweight tafsirs (<10 MB total) on first launch, respects user deletions, and fast-fails offline',
    () async {
      final manager = TafsirOfflineManager.instance;

      // 1. التوقف السريع عند انقطاع الشبكة دون استنزاف الطلبات ودون تعليم الإكمال
      var offlineRequests = 0;
      final offlineClient = MockClient((_) async {
        offlineRequests++;
        return http.Response('Service Unavailable', 503);
      });

      await manager.startSilentInitialDownloadIfNeeded(
        client: offlineClient,
        initialDelay: Duration.zero,
        batchYield: Duration.zero,
        ignorePersistenceCheck: true,
      );

      expect(offlineRequests, lessThanOrEqualTo(6));
      expect(manager.isDownloaded(TafsirSource.muyassar), isFalse);
      expect(UserSettingsStorage.instance.silentInitialTafsirsDone, isFalse);

      // 2. التحميل الصامت الكامل للتفاسير الخفيفة السبعة عند توفر الاتصال
      var sawVisibleProgress = false;
      void listener() {
        for (final source in TafsirOfflineManager.silentInitialSources) {
          if (manager.isDownloading(source) ||
              manager.progressFor(source) != null) {
            sawVisibleProgress = true;
          }
        }
      }

      manager.addListener(listener);
      addTearDown(() => manager.removeListener(listener));

      final onlineClient = MockClient((_) async {
        return http.Response(
          '[{"ayah": 1, "text": "<p>تفسير تجريبي</p>"}]',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await manager.startSilentInitialDownloadIfNeeded(
        client: onlineClient,
        initialDelay: Duration.zero,
        batchYield: Duration.zero,
        ignorePersistenceCheck: true,
      );

      expect(sawVisibleProgress, isFalse);
      for (final source in TafsirOfflineManager.silentInitialSources) {
        expect(manager.isDownloaded(source), isTrue);
      }
      expect(manager.isDownloaded(TafsirSource.kids), isTrue);
      expect(UserSettingsStorage.instance.silentInitialTafsirsDone, isTrue);
      expect(
        await manager.getOfflineAyah(TafsirSource.muyassar, 1, 1),
        'تفسير تجريبي',
      );

      // 3. احترام حذف المستخدم وعدم إعادة تحميل التفسير المحذوف تلقائياً
      await manager.deleteDownloadedTafsir(TafsirSource.wasit);
      expect(manager.isDownloaded(TafsirSource.wasit), isFalse);
      expect(
        UserSettingsStorage.instance.userDeletedTafsirs.contains('wasit'),
        isTrue,
      );

      await UserSettingsStorage.instance.setSilentInitialTafsirsDone(false);
      await manager.startSilentInitialDownloadIfNeeded(
        client: onlineClient,
        initialDelay: Duration.zero,
        batchYield: Duration.zero,
        ignorePersistenceCheck: true,
      );

      expect(manager.isDownloaded(TafsirSource.wasit), isFalse);
      expect(UserSettingsStorage.instance.silentInitialTafsirsDone, isTrue);
    },
  );

  testWidgets(
    'Allows hiding and showing the unified reader bottom bar directly and via display settings',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // 1. الإخفاء المباشر من زر السهم في الشريط السفلي ثم الإظهار من الكبسولة العائمة
      expect(
        find.byKey(const ValueKey('reader_bottom_controls')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('show_reader_bar_btn')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('hide_reader_bar_btn')));
      await tester.pumpAndSettle();

      expect(UserSettingsStorage.instance.showReaderBottomBar, isFalse);
      expect(
        find.byKey(const ValueKey('reader_bottom_controls')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('show_reader_bar_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('show_reader_bar_btn')));
      await tester.pumpAndSettle();

      expect(UserSettingsStorage.instance.showReaderBottomBar, isTrue);
      expect(
        find.byKey(const ValueKey('reader_bottom_controls')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('show_reader_bar_btn')), findsNothing);

      // 2. الإخفاء عبر إعدادات العرض والتجاوب
      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await tester.pumpAndSettle();

      final toggleFinder = find.byKey(
        const ValueKey('toggle_reader_bottom_bar_switch'),
      );
      expect(toggleFinder, findsOneWidget);
      await tester.ensureVisible(toggleFinder);
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      expect(UserSettingsStorage.instance.showReaderBottomBar, isFalse);
    },
  );

  testWidgets(
    'Ayah action popover opens Islamic card share sheet and supports both Share as Image (PNG) and Share as Text without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final shareCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ShareService.channel, (call) async {
            shareCalls.add(call);
            if (call.method == 'composeVideo') {
              return <String, Object>{
                'path': '/tmp/ayah_1_1_minshawi_mujawwad.mp4',
                'sizeBytes': 420000,
              };
            }
            return true;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(ShareService.channel, null),
      );

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      final fatihaFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.textSpan != null &&
            w.textSpan!.toPlainText().contains('ٱلۡحَمۡدُ'),
      );
      final fatihaRect = tester.getRect(fatihaFinder);
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();

      // 1. فتح نافذة معاينة بطاقة الآية ثم "مشاركة كصورة" والتحقق من توليد ملف PNG فعلي
      expect(find.byKey(const ValueKey('ayah_action_share')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ayah_action_share')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ayah_share_sheet')), findsOneWidget);
      final cardFinder = find.byKey(const ValueKey('ayah_share_card_preview'));
      expect(cardFinder, findsOneWidget);
      expect(
        find.descendant(of: cardFinder, matching: find.textContaining('الجزء')),
        findsNothing,
      );
      expect(
        find.descendant(of: cardFinder, matching: find.textContaining('ص ')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('share_as_image_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('share_as_text_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('share_as_image_btn')));
      for (int i = 0; i < 40 && shareCalls.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(shareCalls.length, 1);
      expect(shareCalls.first.method, 'shareImage');
      final imgArgs = shareCalls.first.arguments as Map<dynamic, dynamic>;
      final bytes = imgArgs['bytes'] as Uint8List;
      // التحقق من توقيع ملف PNG الصحيح (0x89 0x50 0x4E 0x47)
      expect(bytes.length, greaterThan(500));
      expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      expect(imgArgs['fileName'], endsWith('.png'));
      expect(find.byKey(const ValueKey('ayah_share_sheet')), findsNothing);

      // 2. إعادة فتح نافذة المشاركة وتجربة "مشاركة نص"
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ayah_action_share')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('share_as_text_btn')));
      await tester.pump(const Duration(milliseconds: 1200));

      expect(shareCalls.length, 2);
      expect(shareCalls.last.method, 'shareText');
      final textArgs = shareCalls.last.arguments as Map<dynamic, dynamic>;
      expect(textArgs['text'], contains('سورة الفاتحة'));
      expect(textArgs['text'], contains('﴿'));

      // 3. تجربة وضع "فيديو بالصوت": تصميم خاص للفيديو -> تجهيز وعرض أولاً -> ثم مشاركة الفيديو
      await AudioOfflineManager.instance.resetForTesting(
        store: InMemoryAudioOfflineStore(),
        httpClient: MockClient(
          (_) async => http.Response.bytes(
            const <int>[0x49, 0x44, 0x33, 0x03, 0x00, 0x00, 0x00, 0x00],
            200,
          ),
        ),
      );
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ayah_action_share')));
      await tester.pumpAndSettle();

      // الانتقال لتبويب الفيديو والتحقق من ظهور بطاقة الفيديو الخاصة (المحراب الذهبي) مع اسم القارئ وبدون جزء/صفحة
      expect(find.byKey(const ValueKey('share_mode_video')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('share_mode_video')));
      await tester.pumpAndSettle();

      final videoCardFinder = find.byKey(
        const ValueKey('ayah_video_card_preview'),
      );
      expect(videoCardFinder, findsOneWidget);
      expect(
        find.descendant(
          of: videoCardFinder,
          matching: find.textContaining('الجزء'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: videoCardFinder,
          matching: find.textContaining('ص '),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: videoCardFinder,
          matching: find.textContaining('المنشاوي'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: videoCardFinder,
          matching: find.byKey(const ValueKey('ayah_video_islamic_progress')),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('share_video_reciter_btn')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('prepare_video_btn')), findsOneWidget);

      // الضغط على "تجهيز وعرض الفيديو" -> يستدعي composeVideo ثم يعرض مشغل المعاينة قبل المشاركة
      await tester.tap(find.byKey(const ValueKey('prepare_video_btn')));
      for (int i = 0; i < 40 && shareCalls.length < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(shareCalls.length, 3);
      expect(shareCalls.last.method, 'composeVideo');
      final composeArgs = shareCalls.last.arguments as Map<dynamic, dynamic>;
      final videoImageBytes = composeArgs['imageBytes'] as Uint8List;
      final videoAudioBytes = composeArgs['audioBytes'] as Uint8List;
      expect(videoImageBytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      expect(videoAudioBytes.sublist(0, 3), [0x49, 0x44, 0x33]);
      expect(composeArgs['fileName'], endsWith('_minshawi_mujawwad.mp4'));
      expect(composeArgs['bgColor'], 0xFF05221B);
      final progressRect = composeArgs['progressRect'] as List<dynamic>;
      expect(progressRect.length, 4);
      expect((progressRect[2] as num).toDouble(), greaterThan(0.5));
      expect((progressRect[3] as num).toDouble(), greaterThan(0.02));

      // النافذة ما زالت مفتوحة على شاشة العرض (المعاينة) وتعرض شريط التقدّم الإسلامي الحي ولم تُفتح المشاركة بعد
      expect(find.byKey(const ValueKey('ayah_share_sheet')), findsOneWidget);
      expect(find.byKey(const ValueKey('video_preview_player')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('video_preview_islamic_progress_overlay')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('video_preview_scrubber')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('video_preview_play_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('share_ready_video_btn')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('edit_video_btn')), findsOneWidget);

      // الضغط على "مشاركة الفيديو" بعد العرض -> يستدعي shareFile بالملف الجاهز ويغلق النافذة
      await tester.tap(find.byKey(const ValueKey('share_ready_video_btn')));
      await tester.pumpAndSettle();

      expect(shareCalls.length, 4);
      expect(shareCalls.last.method, 'shareFile');
      final shareFileArgs = shareCalls.last.arguments as Map<dynamic, dynamic>;
      expect(shareFileArgs['path'], '/tmp/ayah_1_1_minshawi_mujawwad.mp4');
      expect(shareFileArgs['mimeType'], 'video/mp4');
      expect(find.byKey(const ValueKey('ayah_share_sheet')), findsNothing);
    },
  );
}
