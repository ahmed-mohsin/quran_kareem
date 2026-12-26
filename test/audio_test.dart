import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_kareem/app/quran_kareem_app.dart';
import 'package:quran_kareem/core/storage/user_settings_storage.dart';
import 'package:quran_kareem/core/theme/font_scale_controller.dart';
import 'package:quran_kareem/core/widgets/page_flip/mushaf_book_view.dart';
import 'package:quran_kareem/features/quran/presentation/widgets/mushaf_page_card.dart';
import 'package:quran_kareem/features/quran/audio/audio_offline_manager.dart';
import 'package:quran_kareem/features/quran/audio/audio_offline_store.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_controller.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_engine.dart';
import 'package:quran_kareem/features/quran/audio/quran_audio_models.dart';
import 'package:quran_kareem/features/quran/audio/quran_reciter.dart';
import 'package:quran_kareem/features/quran/data/quran_repository.dart';
import 'package:quran_kareem/features/quran/data/tafsir_offline_manager.dart';
import 'package:quran_kareem/features/quran/data/tafsir_offline_store.dart';

void main() {
  late FakeQuranAudioEngine fakeEngine;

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
    fakeEngine = FakeQuranAudioEngine();
    await QuranAudioController.instance.resetForTesting(engine: fakeEngine);
    await QuranRepository.instance.ensureLoaded();
  });

  test('QuranReciters catalog has unique IDs, all 3 styles, and valid URLs', () {
    final ids = QuranReciters.all.map((r) => r.id).toSet();
    expect(ids.length, QuranReciters.all.length);
    expect(QuranReciters.all.length, greaterThanOrEqualTo(18));

    final styles = QuranReciters.all.map((r) => r.style).toSet();
    expect(styles, containsAll(ReciterStyle.values));

    expect(
      QuranReciters.defaultReciter.ayahUrl(2, 255),
      'https://everyayah.com/data/Minshawy_Mujawwad_192kbps/002255.mp3',
    );
    expect(QuranReciters.byId('nonexistent'), QuranReciters.defaultReciter);
  });

  test('QuranAudioController plays, advances, switches reciter, and persists speed', () async {
    final audio = QuranAudioController.instance;
    await audio.playAyah(surahNumber: 1, ayahNumber: 6);
    expect(audio.activeAyahKey, '1:6');
    expect(audio.isPlaying, isTrue);
    expect(fakeEngine.loadedUrls.last, endsWith('/001006.mp3'));

    // عند انتهاء الآية ٦ ينتقل تلقائياً للآية ٧
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:7');

    // تغيير القارئ يعيد تحميل نفس الآية بصوت القارئ الجديد ويحفظه في التخزين
    final alafasy = QuranReciters.byId('alafasy');
    await audio.setReciter(alafasy);
    expect(audio.reciter.id, 'alafasy');
    expect(UserSettingsStorage.instance.audioReciterId, 'alafasy');
    expect(
      fakeEngine.loadedUrls.last,
      'https://everyayah.com/data/Alafasy_128kbps/001007.mp3',
    );

    // سرعة التلاوة
    await audio.setPlaybackSpeed(1.25);
    expect(audio.playbackSpeed, 1.25);
    expect(fakeEngine.currentSpeed, 1.25);
    expect(UserSettingsStorage.instance.audioPlaybackSpeed, 1.25);

    await audio.stop();
    expect(audio.hasActiveSession, isFalse);
  });

  test('Hifz repeat supports single ayah repeat, custom range loop, and pause gap', () async {
    final audio = QuranAudioController.instance;

    // تكرار آية واحدة مرتين ثم التوقف
    await audio.applyRepeatConfig(
      const HifzRepeatConfig(
        scope: AudioRepeatScope.singleAyah,
        ayahRepeatCount: 2,
      ),
    );
    await audio.playAyah(surahNumber: 1, ayahNumber: 1);
    expect(audio.currentAyahIteration, 1);

    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:1');
    expect(audio.currentAyahIteration, 2);
    expect(audio.isPlaying, isTrue);

    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.isPlaying, isFalse);

    // تكرار مدى مخصص (١:٦ إلى ١:٧) بمقدار دورتين
    await audio.applyRepeatConfig(
      const HifzRepeatConfig(
        scope: AudioRepeatScope.customRange,
        ayahRepeatCount: 1,
        rangeRepeatCount: 2,
        rangeStart: AyahRef(surahNumber: 1, ayahNumber: 6),
        rangeEnd: AyahRef(surahNumber: 1, ayahNumber: 7),
      ),
      startImmediately: true,
    );
    expect(audio.activeAyahKey, '1:6');

    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:7');

    // نهاية الدورة الأولى تعود لبداية المدى ١:٦
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:6');
    expect(audio.currentRangeIteration, 2);

    // نهاية الدورة الثانية تتوقف
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:7');
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.isPlaying, isFalse);

    // اختبار السكتة بين الآيات (١ ثانية)
    await audio.applyRepeatConfig(
      const HifzRepeatConfig(
        scope: AudioRepeatScope.singleAyah,
        ayahRepeatCount: 2,
        pauseBetweenAyahsSeconds: 1,
      ),
    );
    await audio.playAyah(surahNumber: 1, ayahNumber: 2);
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.isPausedBetweenAyahs, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    expect(audio.isPausedBetweenAyahs, isFalse);
    expect(audio.currentAyahIteration, 2);
  });

  test('Sleep timer stops on duration, end of page, end of surah, and repeat count', () async {
    final audio = QuranAudioController.instance;

    // 1. مؤقت زمني
    await audio.playAyah(surahNumber: 1, ayahNumber: 1);
    audio.setSleepTimerDuration(const Duration(seconds: 1));
    expect(audio.sleepTimer.isActive, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    expect(audio.sleepTimer.isActive, isFalse);
    expect(audio.isPlaying, isFalse);
    expect(audio.statusNotice, isNotNull);
    audio.clearStatusNotice();

    // 2. الإيقاف بنهاية الصفحة (آية ١:٧ هي آخر آية في صفحة ١)
    await audio.playAyah(surahNumber: 1, ayahNumber: 7);
    audio.setSleepTimerAfterCurrentPage();
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:7');
    expect(audio.isPlaying, isFalse);
    expect(audio.sleepTimer.isActive, isFalse);

    // 3. الإيقاف بنهاية السورة (آية ١:٧ آخر الفاتحة)
    await audio.playAyah(surahNumber: 1, ayahNumber: 7);
    audio.setSleepTimerAfterCurrentSurah();
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.activeAyahKey, '1:7');
    expect(audio.isPlaying, isFalse);
    expect(audio.sleepTimer.isActive, isFalse);

    // 4. الإيقاف بعد عدد تلاوات محدد (٢ تلاوة)
    await audio.playAyah(surahNumber: 1, ayahNumber: 1);
    audio.setSleepTimerAfterRepeats(2);
    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.isPlaying, isTrue);
    expect(audio.sleepTimer.remainingRepeats, 1);

    fakeEngine.simulateCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(audio.isPlaying, isFalse);
    expect(audio.sleepTimer.isActive, isFalse);
  });

  test('AudioOfflineManager downloads surah, serves local path, and deletes', () async {
    final mockClient = MockClient((request) async {
      return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
    });
    final offline = AudioOfflineManager.instance;
    await offline.resetForTesting(
      store: InMemoryAudioOfflineStore(),
      httpClient: mockClient,
    );

    final reciter = QuranReciters.defaultReciter;
    final ok = await offline.downloadSurah(reciter, 1);
    expect(ok, isTrue);
    expect(offline.isSurahDownloaded(reciter.id, 1), isTrue);
    expect(offline.downloadedSurahsCount(reciter.id), 1);
    expect(offline.reciterBytes(reciter.id), 7 * 4);

    await QuranAudioController.instance.playAyah(surahNumber: 1, ayahNumber: 3);
    expect(
      fakeEngine.loadedLocalPaths.last,
      'memory://minshawi_mujawwad/001/003.mp3',
    );

    await offline.deleteSurah(reciter.id, 1);
    expect(offline.isSurahDownloaded(reciter.id, 1), isFalse);
  });

  testWidgets(
    'QuranReaderPage shows Mini Player on Ayah play, auto-flips pages, and opens all audio sheets without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // 1. النقر على آية في الفاتحة -> الضغط على "قراءة" يفتح شريط المشغل المصغر
      final fatihaFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.textSpan != null &&
            w.textSpan!.toPlainText().contains('ٱلۡحَمۡدُ'),
      );
      final fatihaRect = tester.getRect(fatihaFinder);
      await tester.tapAt(Offset(fatihaRect.center.dx, fatihaRect.top + 18));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('ayah_action_play')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.byKey(const ValueKey('quran_audio_mini_player')),
        findsOneWidget,
      );

      // 2. الانتقال إلى آخر آية في الصفحة الأولى ثم إنهاء التلاوة يقلب المصحف تلقائياً للصفحة ٢
      await tester.runAsync(
        () => QuranAudioController.instance.playAyah(
          surahNumber: 1,
          ayahNumber: 7,
        ),
      );
      await tester.pump();
      fakeEngine.simulateCompleted();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(QuranAudioController.instance.activeAyahKey, '2:1');
      expect(find.textContaining('صفحة ٢ • صفحة واحدة'), findsOneWidget);

      // 3. فتح نوافذ القارئ، تكرار الحفظ، ومؤقت الإيقاف على شاشة الموبايل دون overflow
      await tester.tap(find.byKey(const ValueKey('audio_mini_reciter_btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reciter_picker_sheet')),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('audio_mini_repeat_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('hifz_repeat_sheet')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('audio_mini_timer_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sleep_timer_sheet')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      // 4. إغلاق المشغل
      await tester.tap(find.byKey(const ValueKey('audio_mini_stop_btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('quran_audio_mini_player')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Desktop dual-page mode displays audio downloads sheet and keeps spread on page 1-2 during playback',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      await tester.runAsync(
        () => QuranAudioController.instance.playAyah(
          surahNumber: 1,
          ayahNumber: 7,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('quran_audio_mini_player')),
        findsOneWidget,
      );

      // الانتقال إلى ٢:١ في وضع الصفحتين يبقي المستخدم على صفحة ١ - ٢ دون القفز
      await tester.runAsync(() async {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ١ - ٢'), findsOneWidget);

      // فتح نافذة التحميلات أوفلاين من شريط المشغل على سطح المكتب
      await tester.tap(find.byKey(const ValueKey('audio_mini_downloads_btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('audio_downloads_sheet')),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      await QuranAudioController.instance.stop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Tafsir sheet supports Follow Playing Ayah toggle and live syncs as recitation advances',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // تشغيل الآية ٣ من سورة الفاتحة في الخلفية
      await tester.runAsync(
        () => QuranAudioController.instance.playAyah(
          surahNumber: 1,
          ayahNumber: 3,
        ),
      );
      await tester.pumpAndSettle();

      // فتح التفسير على الآية ١ من سورة الفاتحة (عبر النقر على الآية)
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

      expect(find.text('التفسير • سورة الفاتحة (١)'), findsOneWidget);

      // تفعيل خيار "متابعة التلاوة" -> ينتقل التفسير فوراً للآية ٣ الجارية
      await tester.tap(find.byKey(const ValueKey('tafsir_follow_audio_btn')));
      await tester.pumpAndSettle();
      expect(find.text('التفسير • سورة الفاتحة (٣)'), findsOneWidget);

      // عند انتهاء الآية ٣ وانتقال الصوت للآية ٤ يتحدث التفسير تلقائياً للآية ٤
      await tester.runAsync(() async {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();
      expect(find.text('التفسير • سورة الفاتحة (٤)'), findsOneWidget);

      // التنقل اليدوي للآية السابقة يوقف المتابعة التلقائية ولا يجبر القارئ على الرجوع
      await tester.tap(find.byKey(const ValueKey('tafsir_prev_ayah_btn')));
      await tester.pumpAndSettle();
      expect(find.text('التفسير • سورة الفاتحة (٣)'), findsOneWidget);

      // إعادة تفعيل متابعة التلاوة تعيد المزامنة مع الآية ٤ الجارية
      await tester.tap(find.byKey(const ValueKey('tafsir_follow_audio_btn')));
      await tester.pumpAndSettle();
      expect(find.text('التفسير • سورة الفاتحة (٤)'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      await QuranAudioController.instance.stop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Auto-scrolls down zoomed Mushaf page with playing ayah and resets scroll to top (0.0) when auto-flipping to next page',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // تكبير الخط حتى تصبح صفحة ٣ (البقرة ٦ - ١٦) قابلة للتمرير الرأسي
      final fontController = FontScaleScope.of(
        tester.element(find.byType(MushafBookView)),
      );
      fontController.setScale(1.7);
      await tester.pumpAndSettle();

      // تشغيل آخر آية في صفحة ٣ (سورة البقرة آية ١٦) -> تمرير تلقائي نحو أسفل الصفحة
      await tester.runAsync(
        () => QuranAudioController.instance.playAyah(
          surahNumber: 2,
          ayahNumber: 16,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('صفحة ٣'), findsOneWidget);
      final pageScrollView = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: find.byType(MushafPageCard),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(pageScrollView.controller, isNotNull);
      expect(pageScrollView.controller!.position.maxScrollExtent, greaterThan(0));
      expect(pageScrollView.controller!.offset, greaterThan(0));

      // انتهاء الآية ١٦ والانتقال التلقائي إلى أول آية في صفحة ٤ (البقرة ١٧)
      // يجب أن يقلب للصفحة ٤ ويعود التمرير فوراً إلى أول الصفحة (0.0)
      await tester.runAsync(() async {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();

      expect(find.textContaining('صفحة ٤'), findsOneWidget);
      final nextPageScrollView = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: find.byType(MushafPageCard),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(nextPageScrollView.controller!.offset, 0.0);

      await QuranAudioController.instance.stop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Browsing to another Surah keeps current audio playing without yanking page back, and pressing Play switches audio to the viewed Surah',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      // 1. بدء تشغيل صوت آية في الفاتحة
      await tester.runAsync(
        () => QuranAudioController.instance.playAyah(
          surahNumber: 1,
          ayahNumber: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(QuranAudioController.instance.isPlaying, isTrue);
      expect(QuranAudioController.instance.activeAyahKey, '1:2');

      // 2. الذهاب إلى الفهرس واختيار سورة الكهف -> تفتح الكهف ويفضل صوت الفاتحة شغال بدون مقاطعة أو إرجاع قسري
      await tester.tap(find.text('الفهرس'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'كهف');
      await tester.pumpAndSettle();
      await tester.tap(find.text('سورة الكهف'));
      await tester.pumpAndSettle();

      expect(find.textContaining('صفحة ٢٩٣ - ٢٩٤'), findsOneWidget);
      expect(QuranAudioController.instance.isPlaying, isTrue);
      expect(QuranAudioController.instance.activeAyahKey, '1:2');

      // حتى مع انتقال الصوت للآية التالية في الفاتحة (١:٣) يظل المستخدم في صفحة سورة الكهف
      await tester.runAsync(() async {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();
      expect(QuranAudioController.instance.activeAyahKey, '1:3');
      expect(find.textContaining('صفحة ٢٩٣ - ٢٩٤'), findsOneWidget);

      // 3. عند الضغط على زر تشغيل سورة الكهف في المشغل -> تشتغل سورة الكهف (١٨:١) مكان الفاتحة مباشرة
      final playCurrentBtn = find.byKey(
        const ValueKey('audio_mini_play_current_btn'),
      );
      expect(playCurrentBtn, findsOneWidget);
      await tester.tap(playCurrentBtn);
      await tester.pumpAndSettle();

      expect(QuranAudioController.instance.isPlaying, isTrue);
      expect(QuranAudioController.instance.activeAyahKey, '18:1');
      expect(playCurrentBtn, findsNothing);

      // 4. تجربة الدخول لسورة الناس (تبدأ آخر صفحة ٦٠٤) ثم الضغط على تشغيل من قائمة الصوت في الشريط السفلي
      await tester.tap(find.text('الفهرس'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'الناس');
      await tester.pumpAndSettle();
      await tester.tap(find.text('سورة الناس'));
      await tester.pumpAndSettle();

      expect(find.textContaining('صفحة ٦٠٣ - ٦٠٤'), findsOneWidget);
      expect(QuranAudioController.instance.activeAyahKey, '18:1');

      await tester.tap(find.byKey(const ValueKey('action_group_audio')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('تشغيل سورة الناس'));
      await tester.pumpAndSettle();

      expect(QuranAudioController.instance.isPlaying, isTrue);
      expect(QuranAudioController.instance.activeAyahKey, '114:1');

      await QuranAudioController.instance.stop();
      await tester.pumpAndSettle();
    },
  );

  test(
    'Basmalah plays before every surah except Al-Fatihah (1) and At-Tawbah (9), including auto-transitions',
    () async {
      final audio = QuranAudioController.instance;

      // 1. سورة البقرة (2): تبدأ بالبسملة ثم الآية ١ ثم الآية ٢
      await audio.playSurah(2);
      expect(audio.activeAyahKey, '2:1');
      expect(audio.isPlayingBasmalah, isTrue);
      expect(audio.playingBasmalahSurahNumber, 2);
      expect(fakeEngine.loadedUrls.last, endsWith('/001001.mp3'));
      expect(fakeEngine.loadedMetadata.last.title, contains('البسملة'));

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '2:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(audio.playingBasmalahSurahNumber, isNull);
      expect(fakeEngine.loadedUrls.last, endsWith('/002001.mp3'));

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '2:2');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/002002.mp3'));

      // 2. سورة الفاتحة (1): البسملة هي الآية الأولى فلا تتكرر
      await audio.playSurah(1);
      expect(audio.activeAyahKey, '1:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/001001.mp3'));

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '1:2');
      expect(fakeEngine.loadedUrls.last, endsWith('/001002.mp3'));

      // 3. سورة التوبة (9): بدون بسملة سواء عند التشغيل المباشر أو الانتقال من الأنفال (8:75)
      await audio.playSurah(9);
      expect(audio.activeAyahKey, '9:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/009001.mp3'));

      await audio.playAyah(surahNumber: 8, ayahNumber: 75);
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '9:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/009001.mp3'));

      // 4. الانتقال التلقائي: 1:7 -> 2:1 و 112:4 -> 113:1 يبدأ بالبسملة ثم الآية ١
      await audio.playAyah(surahNumber: 1, ayahNumber: 7);
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '2:1');
      expect(audio.isPlayingBasmalah, isTrue);
      expect(fakeEngine.loadedUrls.last, endsWith('/001001.mp3'));

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '2:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/002001.mp3'));

      await audio.playAyah(surahNumber: 112, ayahNumber: 4);
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '113:1');
      expect(audio.isPlayingBasmalah, isTrue);
      expect(fakeEngine.loadedUrls.last, endsWith('/001001.mp3'));

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activeAyahKey, '113:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/113001.mp3'));
    },
  );

  test(
    'Basmalah navigation, reciter switch, hifz repeat, and sleep timer behave accurately',
    () async {
      final audio = QuranAudioController.instance;

      // nextAyah أثناء البسملة ينتقل للآية ١ (وليس ٢)
      await audio.playSurah(2);
      expect(audio.isPlayingBasmalah, isTrue);
      await audio.nextAyah();
      expect(audio.activeAyahKey, '2:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/002001.mp3'));

      // previousAyah من 2:2 يعود لـ 2:1 بدون بسملة
      await audio.nextAyah();
      expect(audio.activeAyahKey, '2:2');
      await audio.previousAyah();
      expect(audio.activeAyahKey, '2:1');
      expect(audio.isPlayingBasmalah, isFalse);
      expect(fakeEngine.loadedUrls.last, endsWith('/002001.mp3'));

      // setReciter أثناء البسملة يعيد تحميل البسملة بصوت القارئ الجديد
      await audio.playSurah(3);
      expect(audio.isPlayingBasmalah, isTrue);
      await audio.setReciter(QuranReciters.byId('alafasy'));
      expect(audio.isPlayingBasmalah, isTrue);
      expect(
        fakeEngine.loadedUrls.last,
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
      );

      // تكرار الحفظ على 2:1 مع سكتة ١ث: البسملة مرة واحدة بدون سكتة ثم تكرار 2:1 مرتين
      await audio.applyRepeatConfig(
        const HifzRepeatConfig(
          scope: AudioRepeatScope.singleAyah,
          ayahRepeatCount: 2,
          pauseBetweenAyahsSeconds: 1,
        ),
      );
      await audio.playAyah(surahNumber: 2, ayahNumber: 1);
      expect(audio.isPlayingBasmalah, isTrue);

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.isPlayingBasmalah, isFalse);
      expect(audio.isPausedBetweenAyahs, isFalse);
      expect(audio.activeAyahKey, '2:1');
      expect(audio.currentAyahIteration, 1);

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.isPausedBetweenAyahs, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 1150));
      expect(audio.isPlayingBasmalah, isFalse);
      expect(audio.currentAyahIteration, 2);

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.isPlaying, isFalse);

      // مؤقت الإيقاف بعد ١ تلاوة على 2:1 لا يُحتسب على البسملة وإنما على الآية ١
      await audio.applyRepeatConfig(const HifzRepeatConfig.off());
      await audio.playAyah(surahNumber: 2, ayahNumber: 1);
      audio.setSleepTimerAfterRepeats(1);
      expect(audio.isPlayingBasmalah, isTrue);

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.isPlaying, isTrue);
      expect(audio.isPlayingBasmalah, isFalse);
      expect(audio.sleepTimer.isActive, isTrue);
      expect(audio.sleepTimer.remainingRepeats, 1);

      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.isPlaying, isFalse);
      expect(audio.sleepTimer.isActive, isFalse);
    },
  );

  test(
    'Offline downloadSurah caches Basmalah (1:1) and playback falls back to local ayah when Basmalah fails',
    () async {
      final mockClient = MockClient((request) async {
        return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
      });
      final offline = AudioOfflineManager.instance;
      await offline.resetForTesting(
        store: InMemoryAudioOfflineStore(),
        httpClient: mockClient,
      );

      final reciter = QuranReciters.defaultReciter;
      final ok = await offline.downloadSurah(reciter, 112);
      expect(ok, isTrue);
      expect(offline.isSurahDownloaded(reciter.id, 112), isTrue);
      expect(offline.isAyahDownloaded(reciter.id, 1, 1), isTrue);

      // اختبار السقوط الآمن عند فشل تحميل البسملة مع وجود الآية ١ محلياً (مثال: 002/001.mp3)
      final store2 = InMemoryAudioOfflineStore();
      await store2.saveAyahBytes(
        reciter.id,
        2,
        1,
        Uint8List.fromList([9, 8, 7]),
      );
      await offline.resetForTesting(
        store: store2,
        httpClient: MockClient((_) async => http.Response('', 500)),
      );

      var setSourceCalls = 0;
      final flakyEngine = _FailFirstSetSourceEngine(
        onShouldFail: () => ++setSourceCalls == 1,
      );
      await QuranAudioController.instance.resetForTesting(engine: flakyEngine);

      await QuranAudioController.instance.playSurah(2);
      expect(QuranAudioController.instance.activeAyahKey, '2:1');
      expect(QuranAudioController.instance.isPlayingBasmalah, isFalse);
      expect(QuranAudioController.instance.errorMessage, isNull);
      expect(
        flakyEngine.loadedLocalPaths.last,
        'memory://minshawi_mujawwad/002/001.mp3',
      );
    },
  );

  testWidgets(
    'QuranAudioMiniPlayer displays Basmalah label during Basmalah and switches to Ayah 1 after completion',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const QuranKareemApp());
      await tester.pumpAndSettle();

      await tester.runAsync(() => QuranAudioController.instance.playSurah(2));
      await tester.pumpAndSettle();

      expect(find.text('سورة البقرة • البسملة'), findsOneWidget);

      await tester.runAsync(() async {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();

      expect(find.text('سورة البقرة • آية ١'), findsOneWidget);

      await QuranAudioController.instance.stop();
      await tester.pumpAndSettle();
    },
  );

  test(
    'Playlist auto-seeds current surah, plays sequentially with Basmalah rules, supports per-surah repeat and per-surah reciter',
    () async {
      final audio = QuranAudioController.instance;
      expect(audio.reciter.id, 'minshawi_mujawwad');

      // 1. بدء الفاتحة عند الآية ٧ ثم إضافة الإخلاص (112) والتوبة (9)
      await audio.playAyah(surahNumber: 1, ayahNumber: 7);
      audio.addSurahToPlaylist(112);
      audio.addSurahToPlaylist(9);

      expect(audio.playlist.map((e) => e.surahNumber).toList(), [1, 112, 9]);
      expect(audio.activePlaylistIndex, 0);

      // تخصيص تكرار الإخلاص مرتين
      audio.updatePlaylistItemRepeatCount(1, 2);

      // انتهاء الفاتحة 1:7 -> يبدأ الإخلاص (دورة 1) بالبسملة ثم الآيات 1..4 بصوت القارئ الأساسي
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activePlaylistIndex, 1);
      expect(audio.currentPlaylistItemIteration, 1);
      expect(audio.isPlayingBasmalah, isTrue);
      expect(audio.activeAyahKey, '112:1');
      expect(
        fakeEngine.loadedUrls.last,
        'https://everyayah.com/data/Minshawy_Mujawwad_192kbps/001001.mp3',
      );

      for (int a = 1; a <= 4; a++) {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(audio.isPlayingBasmalah, isFalse);
        expect(audio.activeAyahKey, '112:$a');
        expect(
          fakeEngine.loadedUrls.last,
          'https://everyayah.com/data/Minshawy_Mujawwad_192kbps/11200$a.mp3',
        );
      }

      // انتهاء الدورة الأولى من الإخلاص -> تبدأ الدورة الثانية بالبسملة
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activePlaylistIndex, 1);
      expect(audio.currentPlaylistItemIteration, 2);
      expect(audio.isPlayingBasmalah, isTrue);
      expect(audio.activeAyahKey, '112:1');

      // تغيير القارئ للسورة النشطة (الإخلاص) أثناء البسملة يعيد تحميلها فوراً بصوت العفاسي دون تغيير الأساسي
      await audio.updatePlaylistItemReciter(1, 'alafasy');
      expect(audio.reciter.id, 'minshawi_mujawwad');
      expect(audio.activeReciter.id, 'alafasy');
      expect(
        fakeEngine.loadedUrls.last,
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
      );

      // إنهاء الدورة الثانية من الإخلاص بصوت العفاسي
      for (int a = 1; a <= 4; a++) {
        fakeEngine.simulateCompleted();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(audio.activeAyahKey, '112:$a');
        expect(
          fakeEngine.loadedUrls.last,
          'https://everyayah.com/data/Alafasy_128kbps/11200$a.mp3',
        );
      }

      // بعد اكتمال الدورتين ينتقل تلقائياً لسورة التوبة (9) بدون بسملة ويعود للقارئ الأساسي
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activePlaylistIndex, 2);
      expect(audio.currentPlaylistItemIteration, 1);
      expect(audio.isPlayingBasmalah, isFalse);
      expect(audio.activeAyahKey, '9:1');
      expect(audio.activeReciter.id, 'minshawi_mujawwad');
      expect(
        fakeEngine.loadedUrls.last,
        'https://everyayah.com/data/Minshawy_Mujawwad_192kbps/009001.mp3',
      );
    },
  );

  test(
    'Playlist reorder, remove, loop, and UserSettingsStorage persistence work properly',
    () async {
      final audio = QuranAudioController.instance;
      audio.addSurahToPlaylist(112, repeatCount: 2, seedCurrentIfActive: false);
      audio.addSurahToPlaylist(
        113,
        reciterId: 'alafasy',
        seedCurrentIfActive: false,
      );
      audio.addSurahToPlaylist(114, seedCurrentIfActive: false);
      audio.setLoopPlaylist(true);

      await audio.playPlaylist(startIndex: 1); // سورة الفلق (113)
      expect(audio.activePlaylistIndex, 1);
      expect(audio.activeAyahKey, '113:1');
      expect(audio.activeReciter.id, 'alafasy');

      // إعادة ترتيب: نقل الفلق (index 1) إلى البداية (index 0) يجب أن يبقي المؤشر يتبعها
      audio.reorderPlaylistItem(1, 0);
      expect(audio.playlist.map((e) => e.surahNumber).toList(), [113, 112, 114]);
      expect(audio.activePlaylistIndex, 0);

      // حذف عنصر بعد المؤشر ثم التحقق من التكرار الكامل للقائمة
      await audio.removePlaylistItemAt(1); // حذف 112
      expect(audio.playlist.map((e) => e.surahNumber).toList(), [113, 114]);
      expect(audio.activePlaylistIndex, 0);

      // القفز لنهاية الناس (114:6) مع تفعيل loopPlaylist يعود لأول عنصر (113)
      await audio.playPlaylist(startIndex: 1);
      await audio.playAyah(
        surahNumber: 114,
        ayahNumber: 6,
        includeBasmalah: false,
        exitPlaylist: false,
      );
      fakeEngine.simulateCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(audio.activePlaylistIndex, 0);
      expect(audio.activeAyahKey, '113:1');
      expect(audio.isPlayingBasmalah, isTrue);

      // التحقق من الحفظ الدائم والاستعادة عبر syncFromStorage
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final savedJson = UserSettingsStorage.instance.audioPlaylistJson;
      expect(savedJson, isNotNull);
      expect(UserSettingsStorage.instance.audioPlaylistLoop, isTrue);

      final secondEngine = FakeQuranAudioEngine();
      await audio.resetForTesting(engine: secondEngine);
      expect(audio.playlist.map((e) => e.surahNumber).toList(), [113, 114]);
      expect(audio.playlist.first.reciterId, 'alafasy');
      expect(audio.loopPlaylist, isTrue);
    },
  );

  Future<void> verifyPlaylistUiFlow(
    WidgetTester tester, {
    required Size size,
    required bool isDualPage,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const QuranKareemApp());
    await tester.pumpAndSettle();

    // 1. بدء تشغيل سورة الفاتحة
    await tester.runAsync(
      () => QuranAudioController.instance.playAyah(
        surahNumber: 1,
        ayahNumber: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(QuranAudioController.instance.activeAyahKey, '1:2');

    // 2. في الموبايل ننتقل للصفحة ٢ (البقرة)، أما في سطح المكتب فصفحتا ١ - ٢ ظاهرتان معاً
    if (!isDualPage) {
      await tester.tap(find.byTooltip('الصفحة التالية (←)').last);
      await tester.pumpAndSettle();
    }

    final baqarahFinder = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.textSpan != null &&
          w.textSpan!.toPlainText().contains('ذَٰلِكَ'),
    );
    final rect = tester.getRect(baqarahFinder.first);
    await tester.tapAt(Offset(rect.center.dx, rect.top + 18));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ayah_action_play')));
    await tester.pumpAndSettle();

    // يجب أن تظهر نافذة الاختيار "تشغيل الآن" مقابل "إضافة إلى قائمة التشغيل"
    expect(find.byKey(const ValueKey('play_or_enqueue_sheet')), findsOneWidget);
    expect(find.text('تشغيل الآن'), findsOneWidget);
    expect(find.text('إضافة إلى قائمة التشغيل'), findsOneWidget);

    // اختيار "إضافة إلى قائمة التشغيل" -> تستمر الفاتحة وتُضاف البقرة بعدها
    await tester.tap(find.byKey(const ValueKey('play_choice_playlist_btn')));
    await tester.pumpAndSettle();

    expect(QuranAudioController.instance.activeAyahKey, '1:2');
    expect(
      QuranAudioController.instance.playlist
          .map((e) => e.surahNumber)
          .toList(),
      [1, 2],
    );

    // 3. فتح نافذة قائمة التشغيل من شريط المشغّل المصغّر
    await tester.tap(find.byKey(const ValueKey('audio_mini_playlist_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('audio_playlist_sheet')), findsOneWidget);

    // زيادة تكرار سورة البقرة إلى ٢×
    await tester.tap(find.byKey(const ValueKey('playlist_repeat_inc_1')));
    await tester.pumpAndSettle();
    expect(QuranAudioController.instance.playlist[1].repeatCount, 2);
    expect(find.text('تكرار ٢×'), findsOneWidget);

    // تغيير قارئ سورة البقرة فقط إلى العفاسي
    await tester.tap(find.byKey(const ValueKey('playlist_reciter_btn_1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('playlist_item_reciter_sheet')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('playlist_reciter_option_alafasy')),
    );
    await tester.pumpAndSettle();

    expect(QuranAudioController.instance.playlist[0].reciterId, isNull);
    expect(QuranAudioController.instance.playlist[1].reciterId, 'alafasy');
    expect(QuranAudioController.instance.reciter.id, 'minshawi_mujawwad');

    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();
    await QuranAudioController.instance.stop();
    QuranAudioController.instance.clearPlaylist();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Mobile: Ayah Play on another surah shows Play Now vs Add to Playlist sheet and playlist settings work without overflow',
    (tester) => verifyPlaylistUiFlow(
      tester,
      size: const Size(390, 844),
      isDualPage: false,
    ),
  );

  testWidgets(
    'Desktop: Ayah Play on another surah shows Play Now vs Add to Playlist sheet and playlist settings work without overflow',
    (tester) => verifyPlaylistUiFlow(
      tester,
      size: const Size(1280, 800),
      isDualPage: true,
    ),
  );
}

class _FailFirstSetSourceEngine extends FakeQuranAudioEngine {
  _FailFirstSetSourceEngine({required this.onShouldFail});

  final bool Function() onShouldFail;

  @override
  Future<void> setSource({
    required String url,
    String? localFilePath,
    required QuranAudioMediaMetadata metadata,
  }) async {
    if (onShouldFail()) {
      throw Exception('basmalah network failure');
    }
    await super.setSource(
      url: url,
      localFilePath: localFilePath,
      metadata: metadata,
    );
  }
}
