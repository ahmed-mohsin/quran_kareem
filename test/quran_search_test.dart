import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_kareem/app/quran_kareem_app.dart';
import 'package:quran_kareem/core/storage/user_settings_storage.dart';
import 'package:quran_kareem/features/quran/audio/audio_offline_manager.dart';
import 'package:quran_kareem/features/quran/audio/audio_offline_store.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_controller.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_engine.dart';
import 'package:quran_kareem/features/quran/data/quran_repository.dart';
import 'package:quran_kareem/features/quran/data/quran_search_engine.dart';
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
    'QuranSearchEngine accurately searches all 6,236 ayahs across Uthmani and Imlai orthography with highlight ranges',
    (tester) async {
      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      expect(QuranRepository.instance.isLoaded, isTrue);
      expect(QuranRepository.instance.indexedAyahsCount, 6236);

      bool hasHit(QuranSearchResponse res, int surah, int ayah) {
        return res.hits.any(
          (h) => h.surahNumber == surah && h.entry.ayah.number == ayah,
        );
      }

      // 1. تجاهل التشكيل وعلامات المصحف العثماني (السكون العثماني ۡ، همزة الوصل ٱ)
      final hamd = QuranRepository.instance.searchQuran('الحمد لله رب العالمين');
      expect(hasHit(hamd, 1, 2), isTrue);

      // 2. الجمع بين الألف المحذوفة إملائياً (ذلك) والألف المثبتة إملائياً (الكتاب)
      final zalika = QuranRepository.instance.searchQuran('ذلك الكتاب');
      expect(hasHit(zalika, 2, 2), isTrue);

      // 3. آية الكرسي
      final kursi = QuranRepository.instance.searchQuran('الله لا اله الا هو');
      expect(hasHit(kursi, 2, 255), isTrue);
      expect(kursi.hits.first.matchKind, QuranSearchMatchKind.exactWordOrPhrase);

      // 4. الرسم العثماني بالواو + ألف خنجرية (الصلاة / الصلوة، الزكاة، الحياة، الربا)
      expect(
        hasHit(QuranRepository.instance.searchQuran('الصلاة'), 2, 3),
        isTrue,
      );
      expect(
        hasHit(QuranRepository.instance.searchQuran('الصلوة'), 2, 3),
        isTrue,
      );
      expect(
        hasHit(QuranRepository.instance.searchQuran('الربا'), 2, 275),
        isTrue,
      );

      // 5. ياء النداء المتصلة في الرسم العثماني (يَٰٓأَيُّهَا، يَٰبَنِيٓ إِسۡرَٰٓءِيلَ)
      expect(
        hasHit(
          QuranRepository.instance.searchQuran('يا ايها الذين امنوا'),
          2,
          104,
        ),
        isTrue,
      );
      expect(
        hasHit(
          QuranRepository.instance.searchQuran('يا بني اسرائيل'),
          2,
          40,
        ),
        isTrue,
      );

      // 6. الياء الصغيرة العالية (إِبۡرَٰهِـۧمَ) والواو الصغيرة (دَاوُۥدُ)
      expect(
        hasHit(QuranRepository.instance.searchQuran('ابراهيم'), 2, 124),
        isTrue,
      );
      expect(
        hasHit(QuranRepository.instance.searchQuran('داود'), 2, 251),
        isTrue,
      );
      expect(
        hasHit(QuranRepository.instance.searchQuran('داوود'), 2, 251),
        isTrue,
      );

      // 7. تجاهل علامة بداية الحزب (۞) عند البحث في بداية الآية (آية النور 24:35)
      final noor = QuranRepository.instance.searchQuran(
        'الله نور السماوات والارض',
      );
      expect(hasHit(noor, 24, 35), isTrue);

      // 8. سورة الشرح (إن مع العسر يسرا)
      final usr = QuranRepository.instance.searchQuran('ان مع العسر يسرا');
      expect(hasHit(usr, 94, 6), isTrue);

      // 9. البحث بكلمات متفرقة في نفس الآية
      final multi = QuranRepository.instance.searchQuran('موسى فرعون');
      expect(multi.totalMatches, greaterThan(5));

      // 10. التصفية حسب السورة + وضع الكلمة المطابقة تماماً
      final sabrAll = QuranRepository.instance.searchQuran('صبر');
      final sabrExact = QuranRepository.instance.searchQuran(
        'صبر',
        exactWordOnly: true,
      );
      expect(sabrAll.totalMatches, greaterThan(sabrExact.totalMatches));
      expect(sabrAll.matchedSurahsCount, greaterThan(10));

      final sabrBaqarah = QuranRepository.instance.searchQuran(
        'الصبر',
        surahNumber: 2,
      );
      expect(sabrBaqarah.hits, isNotEmpty);
      expect(
        sabrBaqarah.hits.every((h) => h.surahNumber == 2),
        isTrue,
      );

      // 11. دقة نطاقات الإبراز داخل النص العثماني الأصلي
      final kursiAyah = QuranRepository.instance.getAyah(2, 255)!;
      final ranges = QuranSearchEngine.findHighlightRanges(
        kursiAyah.ayah.text,
        'السماوات',
      );
      expect(ranges.length, 2);
      for (final r in ranges) {
        final piece = kursiAyah.ayah.text.substring(r.start, r.end);
        expect(piece, contains('سَّمَٰوَٰتِ'));
      }
    },
  );

  testWidgets(
    'Mobile reader opens Quran word search sheet, navigates to Ayat al-Kursi with highlight, and saves search history without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // فتح نافذة البحث مباشرة من زر البحث في الشريط السفلي
      expect(find.byKey(const ValueKey('reader_search_btn')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reader_search_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('quran_search_modal')), findsOneWidget);
      expect(find.text('البحث في المصحف الشريف'), findsOneWidget);

      // البحث عن آية الكرسي بدون تشكيل
      await tester.enterText(
        find.byKey(const ValueKey('quran_search_input')),
        'الله لا اله الا هو',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('quran_search_summary')), findsOneWidget);
      final kursiHit = find.byKey(const ValueKey('quran_search_hit_2_255'));
      expect(kursiHit, findsOneWidget);

      // الضغط على النتيجة يغلق النافذة وينتقل لصفحة ٤٢ مع حفظ سجل البحث
      await tester.tap(kursiHit);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('quran_search_modal')), findsNothing);
      expect(find.textContaining('صفحة ٤٢'), findsOneWidget);
      expect(
        UserSettingsStorage.instance.recentQuranSearches,
        contains('الله لا اله الا هو'),
      );

      // إعادة فتح البحث والتحقق من ظهور سجل البحث الأخير وإمكانية مسحه
      await tester.tap(find.byKey(const ValueKey('reader_search_btn')));
      await tester.pumpAndSettle();
      expect(find.text('عمليات البحث الأخيرة'), findsOneWidget);
      expect(find.text('الله لا اله الا هو'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('quran_search_clear_history_btn')),
      );
      await tester.pumpAndSettle();
      expect(UserSettingsStorage.instance.recentQuranSearches, isEmpty);
    },
  );

  testWidgets(
    'Desktop supports search from study sub-menu and integrated Ayahs search tab inside Surah Index without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // 1. فتح البحث من الأيقونة الفرعية "بحث الآيات" في قائمة أدوات التدبر
      await tester.tap(find.byKey(const ValueKey('action_group_study')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('بحث الآيات'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('quran_search_modal')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('quran_search_input')),
        'الصبر',
      );
      await tester.pumpAndSettle();

      // التصفية حسب سورة البقرة من شريط توزيع السور
      final baqarahChip = find.byKey(
        const ValueKey('quran_search_surah_chip_2'),
      );
      expect(baqarahChip, findsOneWidget);
      await tester.tap(baqarahChip);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('quran_search_hit_2_45')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quran_search_close_btn')));
      await tester.pumpAndSettle();

      // 2. البحث بالكلمة من داخل تبويب "الفهرس" والانتقال المباشر لآية في سورة الشرح (صفحة ٥٩٦)
      await tester.tap(find.text('الفهرس'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ان مع العسر يسرا');
      await tester.pumpAndSettle();

      final searchInAyahsBtn = find.byKey(
        const ValueKey('surah_index_search_in_ayahs_btn'),
      );
      expect(searchInAyahsBtn, findsOneWidget);
      await tester.tap(searchInAyahsBtn);
      await tester.pumpAndSettle();

      final sharhHit = find.byKey(const ValueKey('quran_search_hit_94_6'));
      expect(sharhHit, findsOneWidget);
      await tester.tap(sharhHit);
      await tester.pumpAndSettle();

      // الانتقال تلقائياً لتبويب المصحف عند الصفحة ٥٩٦ (المزدوجة ٥٩٥ - ٥٩٦)
      expect(find.textContaining('صفحة ٥٩٥ - ٥٩٦'), findsOneWidget);
    },
  );
}
