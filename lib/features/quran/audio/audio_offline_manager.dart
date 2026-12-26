import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/quran_repository.dart';
import '../data/sample_mushaf_pages.dart';
import '../data/surah_index_data.dart';
import 'audio_offline_store.dart';
import 'quran_audio_models.dart';
import 'quran_reciter.dart';

/// حالة تقدم تحميل سورة أو صفحة للاستماع بدون إنترنت
@immutable
class AudioDownloadProgress {
  const AudioDownloadProgress({
    required this.taskKey,
    required this.reciterId,
    required this.completed,
    required this.total,
    this.surahNumber,
    this.pageNumber,
  });

  final String taskKey;
  final String reciterId;
  final int? surahNumber;
  final int? pageNumber;
  final int completed;
  final int total;

  double get fraction => total <= 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
}

/// مدير تحميل وتخزين التلاوات الصوتية للعمل بدون إنترنت (أوفلاين)
class AudioOfflineManager extends ChangeNotifier {
  AudioOfflineManager._();

  static final AudioOfflineManager instance = AudioOfflineManager._();

  AudioOfflineStore _store = createAudioOfflineStore();
  http.Client? _injectedClient;

  final Map<String, Map<int, Set<int>>> _indexByReciter =
      <String, Map<int, Set<int>>>{};
  final Map<String, int> _bytesByReciter = <String, int>{};
  final Map<String, AudioDownloadProgress> _activeDownloads =
      <String, AudioDownloadProgress>{};
  final Set<String> _cancelledTasks = <String>{};
  final Set<String> _inFlightSingleAyahs = <String>{};

  bool _initialized = false;

  bool get supportsPersistentFiles => _store.supportsPersistentFiles;

  static String surahTaskKey(String reciterId, int surahNumber) =>
      'surah:$reciterId:$surahNumber';

  static String pageTaskKey(String reciterId, int pageNumber) =>
      'page:$reciterId:$pageNumber';

  Future<void> init({
    AudioOfflineStore? store,
    http.Client? httpClient,
    String? initialReciterId,
  }) async {
    if (store != null) _store = store;
    if (httpClient != null) _injectedClient = httpClient;
    if (_initialized) return;
    _initialized = true;
    await refreshReciterIndex(
      initialReciterId ?? QuranReciters.defaultReciter.id,
    );
  }

  Future<void> refreshReciterIndex(String reciterId) async {
    if (!_store.supportsPersistentFiles) {
      _indexByReciter[reciterId] = <int, Set<int>>{};
      _bytesByReciter[reciterId] = 0;
      notifyListeners();
      return;
    }
    final index = await _store.listDownloadedAyahsByReciter(reciterId);
    final bytes = await _store.getReciterBytes(reciterId);
    _indexByReciter[reciterId] = index;
    _bytesByReciter[reciterId] = bytes;
    notifyListeners();
  }

  bool isAyahDownloaded(String reciterId, int surahNumber, int ayahNumber) {
    return _indexByReciter[reciterId]?[surahNumber]?.contains(ayahNumber) ??
        false;
  }

  int downloadedAyahCountForSurah(String reciterId, int surahNumber) {
    return _indexByReciter[reciterId]?[surahNumber]?.length ?? 0;
  }

  bool isSurahDownloaded(String reciterId, int surahNumber) {
    if (surahNumber < 1 || surahNumber > 114) return false;
    final expected = SurahIndexData.allSurahs[surahNumber - 1].versesCount;
    return downloadedAyahCountForSurah(reciterId, surahNumber) >= expected;
  }

  bool isPageDownloaded(String reciterId, int pageNumber) {
    final pageData = QuranRepository.instance.getPage(pageNumber);
    final ayahs = <AyahRef>[];
    for (final section in pageData.sections) {
      for (final ayah in section.verses) {
        ayahs.add(
          AyahRef(surahNumber: section.surahNumber, ayahNumber: ayah.number),
        );
      }
    }
    if (ayahs.isEmpty) return false;
    for (final ref in ayahs) {
      if (!isAyahDownloaded(reciterId, ref.surahNumber, ref.ayahNumber)) {
        return false;
      }
    }
    return true;
  }

  int downloadedSurahsCount(String reciterId) {
    var count = 0;
    for (int s = 1; s <= 114; s++) {
      if (isSurahDownloaded(reciterId, s)) count++;
    }
    return count;
  }

  int reciterBytes(String reciterId) => _bytesByReciter[reciterId] ?? 0;

  AudioDownloadProgress? progressForTask(String taskKey) =>
      _activeDownloads[taskKey];

  bool isDownloadingTask(String taskKey) =>
      _activeDownloads.containsKey(taskKey);

  Future<String?> getLocalFilePath(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) {
    return _store.getLocalFilePath(reciterId, surahNumber, ayahNumber);
  }

  /// قراءة ملف MP3 للآية من التخزين المحلي أو تحميله فورياً لاستخدامه في مشاركة الفيديو
  Future<Uint8List?> fetchAyahAudioBytes(
    QuranReciter reciter,
    int surahNumber,
    int ayahNumber,
  ) async {
    final cached = await _store.readAyahBytes(
      reciter.id,
      surahNumber,
      ayahNumber,
    );
    if (cached != null && cached.isNotEmpty) return cached;

    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    try {
      final response = await client
          .get(Uri.parse(reciter.ayahUrl(surahNumber, ayahNumber)))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final bytes = response.bodyBytes;
        if (_store.supportsPersistentFiles) {
          unawaited(
            _store
                .saveAyahBytes(reciter.id, surahNumber, ayahNumber, bytes)
                .then((_) {
                  _indexByReciter
                      .putIfAbsent(reciter.id, () => <int, Set<int>>{})
                      .putIfAbsent(surahNumber, () => <int>{})
                      .add(ayahNumber);
                  _bytesByReciter[reciter.id] =
                      (_bytesByReciter[reciter.id] ?? 0) + bytes.length;
                  notifyListeners();
                }),
          );
        }
        return bytes;
      }
    } catch (_) {
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
    return null;
  }

  void cancelDownload(String taskKey) {
    if (_activeDownloads.containsKey(taskKey)) {
      _cancelledTasks.add(taskKey);
    }
  }

  /// تحميل جميع آيات سورة كاملة للاستماع بدون إنترنت
  Future<bool> downloadSurah(QuranReciter reciter, int surahNumber) async {
    if (!_store.supportsPersistentFiles) return false;
    if (surahNumber < 1 || surahNumber > 114) return false;
    final taskKey = surahTaskKey(reciter.id, surahNumber);
    if (_activeDownloads.containsKey(taskKey)) return false;

    final verseCount = SurahIndexData.allSurahs[surahNumber - 1].versesCount;
    final refs = <AyahRef>[
      for (int a = 1; a <= verseCount; a++)
        AyahRef(surahNumber: surahNumber, ayahNumber: a),
    ];

    final ok = await _downloadAyahRefs(
      taskKey: taskKey,
      reciter: reciter,
      refs: refs,
      surahNumber: surahNumber,
    );
    if (surahNumber > 1 &&
        surahNumber != 9 &&
        !isAyahDownloaded(reciter.id, 1, 1)) {
      await cacheAyahInBackground(reciter, 1, 1);
    }
    return ok;
  }

  /// تحميل جميع آيات صفحة واحدة من المصحف للاستماع بدون إنترنت
  Future<bool> downloadPage(QuranReciter reciter, int pageNumber) async {
    if (!_store.supportsPersistentFiles) return false;
    final taskKey = pageTaskKey(reciter.id, pageNumber);
    if (_activeDownloads.containsKey(taskKey)) return false;

    final pageData = QuranRepository.instance.getPage(pageNumber);
    final refs = <AyahRef>[
      for (final section in pageData.sections)
        for (final ayah in section.verses)
          AyahRef(surahNumber: section.surahNumber, ayahNumber: ayah.number),
    ];
    if (refs.isEmpty) return false;

    final ok = await _downloadAyahRefs(
      taskKey: taskKey,
      reciter: reciter,
      refs: refs,
      pageNumber: pageNumber,
    );
    final needsBasmalah = pageData.sections.any(
      (section) =>
          section.verses.isNotEmpty &&
          section.verses.first.number == 1 &&
          section.surahNumber > 1 &&
          section.surahNumber != 9,
    );
    if (needsBasmalah && !isAyahDownloaded(reciter.id, 1, 1)) {
      await cacheAyahInBackground(reciter, 1, 1);
    }
    return ok;
  }

  Future<bool> _downloadAyahRefs({
    required String taskKey,
    required QuranReciter reciter,
    required List<AyahRef> refs,
    int? surahNumber,
    int? pageNumber,
  }) async {
    _cancelledTasks.remove(taskKey);
    final existingMap = _indexByReciter.putIfAbsent(
      reciter.id,
      () => <int, Set<int>>{},
    );

    final missing = <AyahRef>[];
    var alreadyCount = 0;
    for (final ref in refs) {
      if (await _store.hasAyah(reciter.id, ref.surahNumber, ref.ayahNumber)) {
        existingMap
            .putIfAbsent(ref.surahNumber, () => <int>{})
            .add(ref.ayahNumber);
        alreadyCount++;
      } else {
        missing.add(ref);
      }
    }

    if (missing.isEmpty) {
      await refreshReciterIndex(reciter.id);
      return true;
    }

    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    var completed = alreadyCount;
    var failed = false;

    _activeDownloads[taskKey] = AudioDownloadProgress(
      taskKey: taskKey,
      reciterId: reciter.id,
      surahNumber: surahNumber,
      pageNumber: pageNumber,
      completed: completed,
      total: refs.length,
    );
    notifyListeners();

    try {
      const batchSize = 4;
      for (int i = 0; i < missing.length; i += batchSize) {
        if (_cancelledTasks.contains(taskKey)) {
          failed = true;
          break;
        }
        final end = math.min(i + batchSize, missing.length);
        final batch = missing.sublist(i, end);

        final results = await Future.wait<bool>(
          batch.map((ref) async {
            if (_cancelledTasks.contains(taskKey)) return false;
            try {
              final url = reciter.ayahUrl(ref.surahNumber, ref.ayahNumber);
              final response = await client
                  .get(Uri.parse(url))
                  .timeout(const Duration(seconds: 15));
              if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
                await _store.saveAyahBytes(
                  reciter.id,
                  ref.surahNumber,
                  ref.ayahNumber,
                  response.bodyBytes,
                );
                _indexByReciter
                    .putIfAbsent(reciter.id, () => <int, Set<int>>{})
                    .putIfAbsent(ref.surahNumber, () => <int>{})
                    .add(ref.ayahNumber);
                return true;
              }
            } catch (_) {}
            return false;
          }),
        );

        for (final ok in results) {
          if (ok) {
            completed++;
          } else {
            failed = true;
          }
        }

        _activeDownloads[taskKey] = AudioDownloadProgress(
          taskKey: taskKey,
          reciterId: reciter.id,
          surahNumber: surahNumber,
          pageNumber: pageNumber,
          completed: completed,
          total: refs.length,
        );
        notifyListeners();
      }
    } finally {
      _activeDownloads.remove(taskKey);
      _cancelledTasks.remove(taskKey);
      if (ownsClient) {
        client.close();
      }
      await refreshReciterIndex(reciter.id);
    }

    return !failed && completed >= refs.length;
  }

  /// حفظ آية واحدة في الخلفية أثناء التلاوة لتسريع التكرار والاستماع لاحقاً
  Future<void> cacheAyahInBackground(
    QuranReciter reciter,
    int surahNumber,
    int ayahNumber,
  ) async {
    if (!_store.supportsPersistentFiles) return;
    if (isAyahDownloaded(reciter.id, surahNumber, ayahNumber)) return;
    final key = '${reciter.id}:$surahNumber:$ayahNumber';
    if (!_inFlightSingleAyahs.add(key)) return;

    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    try {
      if (await _store.hasAyah(reciter.id, surahNumber, ayahNumber)) return;
      final response = await client
          .get(Uri.parse(reciter.ayahUrl(surahNumber, ayahNumber)))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        await _store.saveAyahBytes(
          reciter.id,
          surahNumber,
          ayahNumber,
          response.bodyBytes,
        );
        _indexByReciter
            .putIfAbsent(reciter.id, () => <int, Set<int>>{})
            .putIfAbsent(surahNumber, () => <int>{})
            .add(ayahNumber);
        _bytesByReciter[reciter.id] =
            (_bytesByReciter[reciter.id] ?? 0) + response.bodyBytes.length;
        notifyListeners();
      }
    } catch (_) {
    } finally {
      _inFlightSingleAyahs.remove(key);
      if (ownsClient) {
        client.close();
      }
    }
  }

  Future<void> deleteSurah(String reciterId, int surahNumber) async {
    await _store.deleteSurah(reciterId, surahNumber);
    await refreshReciterIndex(reciterId);
  }

  Future<void> deleteReciter(String reciterId) async {
    await _store.deleteReciter(reciterId);
    await refreshReciterIndex(reciterId);
  }

  static String formatBytesAr(int bytes) {
    if (bytes <= 0) return '٠ ب';
    if (bytes < 1024) return '${toArabicDigits(bytes)} ب';
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).round();
      return '${toArabicDigits(kb)} ك.ب';
    }
    final mb = (bytes / (1024 * 1024));
    final whole = mb.floor();
    final tenths = ((mb - whole) * 10).round();
    if (tenths == 0 || tenths == 10) {
      return '${toArabicDigits(tenths == 10 ? whole + 1 : whole)} م.ب';
    }
    return '${toArabicDigits(whole)}.${toArabicDigits(tenths)} م.ب';
  }

  @visibleForTesting
  Future<void> resetForTesting({
    AudioOfflineStore? store,
    http.Client? httpClient,
  }) async {
    _store = store ?? InMemoryAudioOfflineStore();
    _injectedClient = httpClient;
    _indexByReciter.clear();
    _bytesByReciter.clear();
    _activeDownloads.clear();
    _cancelledTasks.clear();
    _inFlightSingleAyahs.clear();
    _initialized = false;
    await init(store: _store, httpClient: httpClient);
  }
}
