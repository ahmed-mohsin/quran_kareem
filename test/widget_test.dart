import 'dart:ui'
    show
        DisplayFeature,
        DisplayFeatureState,
        DisplayFeatureType,
        PointerDeviceKind;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_kareem/app/quran_kareem_app.dart';
import 'package:quran_kareem/core/theme/app_colors_extension.dart';
import 'package:quran_kareem/core/theme/app_theme_mode.dart';
import 'package:quran_kareem/core/theme/font_scale_controller.dart';
import 'package:quran_kareem/core/theme/mushaf_theme_colors.dart';
import 'package:quran_kareem/core/theme/quran_font_family.dart';
import 'package:quran_kareem/core/theme/theme_controller.dart';
import 'package:quran_kareem/core/widgets/page_flip/mushaf_book_view.dart';
import 'package:quran_kareem/features/quran/data/quran_api_service.dart';
import 'package:quran_kareem/features/quran/data/quran_repository.dart';

void main() {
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

      // 3. التحقق من التبديل لوضع ميدنايت (Midnight Navy)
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

      // التأكد من عدم وجود قسم منفصل للتأثيرات وأن Chromatic موجود ضمن الثيمات الموحدة
      expect(find.textContaining('OnePlus Reading Effect'), findsNothing);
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
}
