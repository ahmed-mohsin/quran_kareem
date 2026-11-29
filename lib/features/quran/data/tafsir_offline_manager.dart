import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/storage/user_settings_storage.dart';
import 'kids_tafsir_data.dart';
import 'quran_api_service.dart';
import 'tafsir_offline_store.dart';

/// حالة تقدم تحميل تفسير للعمل بدون إنترنت
@immutable
class TafsirDownloadProgress {
  const TafsirDownloadProgress({
    required this.completed,
    required this.total,
    this.cancelled = false,
  });

  final int completed;
  final int total;
  final bool cancelled;

  double get fraction => total > 0 ? (completed / total).clamp(0.0, 1.0) : 0.0;

  int get percentage => (fraction * 100).round();

  TafsirDownloadProgress copyWith({
    int? completed,
    int? total,
    bool? cancelled,
  }) {
    return TafsirDownloadProgress(
      completed: completed ?? this.completed,
      total: total ?? this.total,
      cancelled: cancelled ?? this.cancelled,
    );
  }
}

/// مدير التحميل الاختياري وحفظ التفاسير للعمل بدون إنترنت
class TafsirOfflineManager extends ChangeNotifier {
  TafsirOfflineManager._();

  static final TafsirOfflineManager instance = TafsirOfflineManager._();

  static const String _shaarawySurahPrefix = '__surah_';

  /// التفاسير الخفيفة التي تُحمَّل تلقائياً بشكل صامت عند أول تشغيل (إجمالي ~١٠ م.ب مضغوطة)
  static const List<TafsirSource> silentInitialSources = <TafsirSource>[
    TafsirSource.muyassar,
    TafsirSource.mukhtasar,
    TafsirSource.wordMeanings,
    TafsirSource.jalalayn,
    TafsirSource.saadi,
    TafsirSource.tadabbur,
    TafsirSource.wasit,
  ];

  TafsirOfflineStore _store = createTafsirOfflineStore();
  bool _initialized = false;
  Future<void>? _initFuture;
  bool _silentDownloadRunning = false;

  final Set<String> _storedKeys = <String>{};
  final Map<String, Map<String, String>> _loadedBooks =
      <String, Map<String, String>>{};
  final Map<TafsirSource, TafsirDownloadProgress> _activeDownloads =
      <TafsirSource, TafsirDownloadProgress>{};
  final Set<TafsirSource> _dismissedPrompts = <TafsirSource>{};
  final Set<TafsirSource> _silentCancelledSources = <TafsirSource>{};

  bool get supportsPersistentFiles => _store.supportsPersistentFiles;
  bool get isSilentDownloadRunning => _silentDownloadRunning;

  /// تهيئة قائمة الكتب المحفوظة عند بدء التشغيل
  Future<void> init({bool force = false}) {
    if (_initialized && !force) return Future.value();
    if (force) {
      _initialized = false;
      _initFuture = null;
    }
    return _initFuture ??= _loadStoredKeys();
  }

  Future<void> _loadStoredKeys() async {
    try {
      final keys = await _store.listStoredKeys();
      _storedKeys
        ..clear()
        ..addAll(keys);
      _initialized = true;
      notifyListeners();
    } catch (_) {
      _initFuture = null;
    }
  }

  bool isDownloaded(TafsirSource source) {
    if (source == TafsirSource.kids) {
      return _storedKeys.contains(TafsirSource.mukhtasar.name) &&
          _storedKeys.contains(TafsirSource.wordMeanings.name);
    }
    return _storedKeys.contains(source.name);
  }

  bool isShaarawySurahDownloaded(int surahNumber) {
    final map = _loadedBooks[TafsirSource.shaarawy.name];
    return map?['$_shaarawySurahPrefix$surahNumber'] == '1';
  }

  TafsirDownloadProgress? progressFor(TafsirSource source) =>
      _activeDownloads[source];

  bool isDownloading(TafsirSource source) =>
      _activeDownloads.containsKey(source);

  bool isPromptDismissed(TafsirSource source) =>
      _dismissedPrompts.contains(source);

  void dismissPrompt(TafsirSource source) {
    if (_dismissedPrompts.add(source)) {
      notifyListeners();
    }
  }

  void clearDismissedPrompt(TafsirSource source) {
    if (_dismissedPrompts.remove(source)) {
      notifyListeners();
    }
  }

  Future<Map<String, String>?> _ensureBookLoaded(String key) async {
    final cached = _loadedBooks[key];
    if (cached != null) return cached;
    if (!_storedKeys.contains(key)) return null;

    final loaded = await _store.readBook(key);
    if (loaded != null) {
      _loadedBooks[key] = loaded;
      return loaded;
    }
    return null;
  }

  /// إرجاع تفسير آية من المخزن المحلي إن وُجد (للقراءة السريعة دون إنترنت)
  Future<String?> getOfflineAyah(
    TafsirSource source,
    int surahNumber,
    int ayahNumber,
  ) async {
    final key = '$surahNumber:$ayahNumber';

    if (source == TafsirSource.kids) {
      final builtIn = KidsTafsirData.getKidsExplanation(
        surahNumber,
        ayahNumber,
      );
      if (builtIn != null) return builtIn;

      final mukhtasarMap = await _ensureBookLoaded(TafsirSource.mukhtasar.name);
      final wordsMap = await _ensureBookLoaded(TafsirSource.wordMeanings.name);
      final mukhtasar = mukhtasarMap?[key];
      final words = wordsMap?[key];
      if (mukhtasar == null && words == null) return null;

      final buffer = StringBuffer();
      if (mukhtasar != null) {
        buffer.writeln('✨ المعنى المبسط:');
        buffer.writeln(mukhtasar);
      }
      if (words != null) {
        if (buffer.isNotEmpty) buffer.writeln();
        buffer.writeln('📖 معاني الكلمات:');
        buffer.writeln(words);
      }
      return buffer.toString().trim();
    }

    final map = await _ensureBookLoaded(source.name);
    return map?[key];
  }

  /// حفظ آية منفردة في الكاش الدائم (مفيد لخواطر الشعراوي المقروءة)
  Future<void> saveSingleAyahOffline(
    TafsirSource source,
    int surahNumber,
    int ayahNumber,
    String text,
  ) async {
    if (text.trim().isEmpty) return;
    final existing = await _ensureBookLoaded(source.name) ?? <String, String>{};
    existing['$surahNumber:$ayahNumber'] = text;
    await _persistBook(source.name, existing);
  }

  Future<void> _persistBook(String key, Map<String, String> entries) async {
    _loadedBooks[key] = entries;
    _storedKeys.add(key);
    await _store.writeBook(key, entries);
    notifyListeners();
  }

  void cancelDownload(TafsirSource source) {
    final current = _activeDownloads[source];
    if (current == null || current.cancelled) return;
    _activeDownloads[source] = current.copyWith(cancelled: true);
    notifyListeners();
  }

  /// تحميل كتاب التفسير كاملاً (١١٤ سورة) وحفظه مضغوطاً على الجهاز للعمل دون إنترنت
  Future<bool> downloadFullTafsir(
    TafsirSource source, {
    http.Client? client,
  }) async {
    if (isDownloading(source)) return false;

    if (source == TafsirSource.kids) {
      _silentCancelledSources.addAll(const [
        TafsirSource.mukhtasar,
        TafsirSource.wordMeanings,
      ]);
      unawaited(
        UserSettingsStorage.instance.clearTafsirUserDeleted(
          TafsirSource.mukhtasar.name,
        ),
      );
      unawaited(
        UserSettingsStorage.instance.clearTafsirUserDeleted(
          TafsirSource.wordMeanings.name,
        ),
      );
      return _downloadKidsOfflineBundle(client: client);
    }

    _silentCancelledSources.add(source);
    unawaited(UserSettingsStorage.instance.clearTafsirUserDeleted(source.name));

    final slug = source.spa5kSlug;
    if (slug == null) return false;

    const totalSurahs = 114;
    _dismissedPrompts.remove(source);
    _activeDownloads[source] = const TafsirDownloadProgress(
      completed: 0,
      total: totalSurahs,
    );
    notifyListeners();

    final ownClient = client == null;
    final httpClient = client ?? http.Client();
    final entries = <String, String>{};
    var loadedSurahs = 0;

    try {
      const batchSize = 6;
      for (int start = 1; start <= totalSurahs; start += batchSize) {
        if (_activeDownloads[source]?.cancelled ?? true) {
          return false;
        }
        final end = (start + batchSize - 1).clamp(1, totalSurahs);
        final futures = <Future<int>>[
          for (int surah = start; surah <= end; surah++)
            _fetchSpa5kSurahIntoMap(
              httpClient: httpClient,
              slug: slug,
              surahNumber: surah,
              targetMap: entries,
            ),
        ];

        final results = await Future.wait(futures);
        loadedSurahs += results.where((count) => count > 0).length;

        if (_activeDownloads[source]?.cancelled ?? true) {
          return false;
        }
        _activeDownloads[source] = TafsirDownloadProgress(
          completed: end,
          total: totalSurahs,
        );
        notifyListeners();
      }

      if (_activeDownloads[source]?.cancelled ?? true) {
        return false;
      }

      if (loadedSurahs < 110 || entries.isEmpty) {
        return false;
      }

      await _persistBook(source.name, entries);
      return true;
    } catch (_) {
      return false;
    } finally {
      _activeDownloads.remove(source);
      if (ownClient) httpClient.close();
      notifyListeners();
    }
  }

  Future<bool> _downloadKidsOfflineBundle({http.Client? client}) async {
    const needed = [TafsirSource.mukhtasar, TafsirSource.wordMeanings];
    final toDownload = needed.where((s) => !isDownloaded(s)).toList();
    if (toDownload.isEmpty) return true;

    final total = toDownload.length * 114;
    _dismissedPrompts.remove(TafsirSource.kids);
    _activeDownloads[TafsirSource.kids] = TafsirDownloadProgress(
      completed: 0,
      total: total,
    );
    notifyListeners();

    final ownClient = client == null;
    final httpClient = client ?? http.Client();

    try {
      var offset = 0;
      for (final subSource in toDownload) {
        final slug = subSource.spa5kSlug!;
        final entries = <String, String>{};
        var loadedSurahs = 0;

        for (int start = 1; start <= 114; start += 6) {
          if (_activeDownloads[TafsirSource.kids]?.cancelled ?? true) {
            return false;
          }
          final end = (start + 5).clamp(1, 114);
          final counts = await Future.wait([
            for (int s = start; s <= end; s++)
              _fetchSpa5kSurahIntoMap(
                httpClient: httpClient,
                slug: slug,
                surahNumber: s,
                targetMap: entries,
              ),
          ]);
          loadedSurahs += counts.where((c) => c > 0).length;
          if (_activeDownloads[TafsirSource.kids]?.cancelled ?? true) {
            return false;
          }
          _activeDownloads[TafsirSource.kids] = TafsirDownloadProgress(
            completed: offset + end,
            total: total,
          );
          notifyListeners();
        }

        if (loadedSurahs < 110 || entries.isEmpty) return false;
        await _persistBook(subSource.name, entries);
        offset += 114;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      _activeDownloads.remove(TafsirSource.kids);
      if (ownClient) httpClient.close();
      notifyListeners();
    }
  }

  /// تحميل سورة محددة من تفسير الشيخ الشعراوي للعمل بدون إنترنت
  Future<bool> downloadShaarawySurah(
    int surahNumber,
    int ayahCount, {
    http.Client? client,
  }) async {
    const source = TafsirSource.shaarawy;
    if (isDownloading(source) || ayahCount <= 0) return false;

    _dismissedPrompts.remove(source);
    _activeDownloads[source] = TafsirDownloadProgress(
      completed: 0,
      total: ayahCount,
    );
    notifyListeners();

    final ownClient = client == null;
    final httpClient = client ?? http.Client();

    try {
      final existing =
          await _ensureBookLoaded(source.name) ?? <String, String>{};
      var successCount = 0;

      const batchSize = 4;
      for (int start = 1; start <= ayahCount; start += batchSize) {
        if (_activeDownloads[source]?.cancelled ?? true) {
          return false;
        }
        final end = (start + batchSize - 1).clamp(1, ayahCount);
        final results = await Future.wait([
          for (int ayah = start; ayah <= end; ayah++)
            _fetchShaarawyAyah(httpClient, surahNumber, ayah),
        ]);

        for (int i = 0; i < results.length; i++) {
          final text = results[i];
          if (text != null && text.isNotEmpty) {
            existing['$surahNumber:${start + i}'] = text;
            successCount++;
          }
        }

        if (_activeDownloads[source]?.cancelled ?? true) {
          return false;
        }
        _activeDownloads[source] = TafsirDownloadProgress(
          completed: end,
          total: ayahCount,
        );
        notifyListeners();
      }

      if (successCount == 0) return false;
      existing['$_shaarawySurahPrefix$surahNumber'] = '1';
      await _persistBook(source.name, existing);
      return true;
    } catch (_) {
      return false;
    } finally {
      _activeDownloads.remove(source);
      if (ownClient) httpClient.close();
      notifyListeners();
    }
  }

  Future<int> _fetchSpa5kSurahIntoMap({
    required http.Client httpClient,
    required String slug,
    required int surahNumber,
    required Map<String, String> targetMap,
  }) async {
    final urls = [
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/$slug/$surahNumber.json',
      'https://raw.githubusercontent.com/spa5k/tafsir_api/main/tafsir/$slug/$surahNumber.json',
    ];

    for (final url in urls) {
      try {
        final response = await httpClient
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 12));
        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(response.body);
        if (decoded is! List) continue;

        var count = 0;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final ayahNum = item['ayah'];
            final rawText = item['text'] as String?;
            if (ayahNum is int && rawText != null) {
              final cleaned = QuranApiService.cleanTafsirHtml(rawText);
              if (cleaned.isNotEmpty) {
                targetMap['$surahNumber:$ayahNum'] = cleaned;
                count++;
              }
            }
          }
        }
        if (count > 0) return count;
      } catch (_) {}
    }
    return 0;
  }

  Future<String?> _fetchShaarawyAyah(
    http.Client httpClient,
    int surahNumber,
    int ayahNumber,
  ) async {
    try {
      final uri = Uri.parse(
        'https://api.quranpedia.net/v1/ayah/$surahNumber/$ayahNumber/book/18',
      );
      final response = await httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final contentList = json['content'] as List<dynamic>?;
      if (contentList == null || contentList.isEmpty) return null;

      final blocks = <String>[];
      for (final item in contentList) {
        if (item is Map<String, dynamic>) {
          final raw = item['text'] as String?;
          if (raw != null) {
            final cleaned = QuranApiService.cleanTafsirHtml(raw);
            if (cleaned.isNotEmpty) blocks.add(cleaned);
          }
        }
      }
      return blocks.isEmpty ? null : blocks.join('\n\n');
    } catch (_) {
      return null;
    }
  }

  /// تحميل صامت في الخلفية للتفاسير الخفيفة (< ١٠ م.ب مضغوطة) عند أول تشغيل للتطبيق
  Future<void> startSilentInitialDownloadIfNeeded({
    http.Client? client,
    Duration initialDelay = const Duration(seconds: 2),
    Duration batchYield = const Duration(milliseconds: 80),
    bool ignorePersistenceCheck = false,
  }) async {
    if (_silentDownloadRunning) return;
    if (!ignorePersistenceCheck && !supportsPersistentFiles) return;
    if (UserSettingsStorage.instance.silentInitialTafsirsDone) return;

    _silentDownloadRunning = true;
    final ownClient = client == null;
    final httpClient = client ?? http.Client();

    try {
      await init();
      if (initialDelay > Duration.zero) {
        await Future<void>.delayed(initialDelay);
      }

      for (final source in silentInitialSources) {
        final deleted = UserSettingsStorage.instance.userDeletedTafsirs;
        if (isDownloaded(source) ||
            deleted.contains(source.name) ||
            isDownloading(source) ||
            _silentCancelledSources.contains(source)) {
          continue;
        }

        final slug = source.spa5kSlug;
        if (slug == null) continue;

        final entries = <String, String>{};
        var loadedSurahs = 0;
        var aborted = false;
        const totalSurahs = 114;
        const batchSize = 3;

        for (int start = 1; start <= totalSurahs; start += batchSize) {
          if (isDownloading(source) ||
              _silentCancelledSources.contains(source)) {
            aborted = true;
            break;
          }

          final end = (start + batchSize - 1).clamp(1, totalSurahs);
          final counts = await Future.wait<int>([
            for (int surah = start; surah <= end; surah++)
              _fetchSpa5kSurahIntoMap(
                httpClient: httpClient,
                slug: slug,
                surahNumber: surah,
                targetMap: entries,
              ),
          ]);

          final batchLoaded = counts.where((c) => c > 0).length;
          if (start == 1 && batchLoaded == 0) {
            // لا يوجد اتصال بالشبكة حالياً: نتوقف بهدوء ونعيد المحاولة في التشغيل القادم
            return;
          }
          loadedSurahs += batchLoaded;

          if (batchYield > Duration.zero && end < totalSurahs) {
            await Future<void>.delayed(batchYield);
          }
        }

        if (aborted ||
            isDownloading(source) ||
            _silentCancelledSources.contains(source)) {
          continue;
        }

        if (loadedSurahs >= 110 && entries.isNotEmpty) {
          await _store.writeBook(source.name, entries);
          _storedKeys.add(source.name);
          notifyListeners();
        }
      }

      final deleted = UserSettingsStorage.instance.userDeletedTafsirs;
      final allHandled = silentInitialSources.every(
        (s) => isDownloaded(s) || deleted.contains(s.name),
      );
      if (allHandled) {
        await UserSettingsStorage.instance.setSilentInitialTafsirsDone(true);
      }
    } catch (_) {
      // نتجاهل الأخطاء المؤقتة بصمت ليكمل التحميل في التشغيل القادم
    } finally {
      _silentDownloadRunning = false;
      if (ownClient) httpClient.close();
    }
  }

  /// حذف النسخة المحفوظة لتوفير المساحة
  Future<void> deleteDownloadedTafsir(TafsirSource source) async {
    if (source == TafsirSource.kids) {
      _silentCancelledSources.addAll(const [
        TafsirSource.mukhtasar,
        TafsirSource.wordMeanings,
      ]);
      await _deleteSingleBook(TafsirSource.mukhtasar.name);
      await _deleteSingleBook(TafsirSource.wordMeanings.name);
      await UserSettingsStorage.instance.markTafsirUserDeleted(
        TafsirSource.mukhtasar.name,
      );
      await UserSettingsStorage.instance.markTafsirUserDeleted(
        TafsirSource.wordMeanings.name,
      );
    } else {
      _silentCancelledSources.add(source);
      await _deleteSingleBook(source.name);
      await UserSettingsStorage.instance.markTafsirUserDeleted(source.name);
    }
    QuranApiService.instance.clearMemoryCacheFor(source);
    notifyListeners();
  }

  Future<void> _deleteSingleBook(String key) async {
    _storedKeys.remove(key);
    _loadedBooks.remove(key);
    await _store.deleteBook(key);
  }

  /// حفظ كتاب مباشرة من الاختبارات للتحقق من القراءة الأوفلاين دون إنترنت
  @visibleForTesting
  Future<void> saveBookForTesting(
    TafsirSource source,
    Map<String, String> entries,
  ) async {
    await _persistBook(source.name, Map<String, String>.from(entries));
  }

  @visibleForTesting
  Future<void> resetForTesting({TafsirOfflineStore? store}) async {
    _store = store ?? InMemoryTafsirOfflineStore();
    _initialized = false;
    _initFuture = null;
    _silentDownloadRunning = false;
    _storedKeys.clear();
    _loadedBooks.clear();
    _activeDownloads.clear();
    _dismissedPrompts.clear();
    _silentCancelledSources.clear();
    await init(force: true);
  }
}
