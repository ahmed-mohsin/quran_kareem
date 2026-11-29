import 'dart:typed_data';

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
      'https://everyayah.com/data/Husary_128kbps/002255.mp3',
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
      'memory://husary_murattal/001/003.mp3',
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
}
