import 'dart:typed_data';

import 'audio_offline_store_web.dart'
    if (dart.library.io) 'audio_offline_store_io.dart'
    as impl;

/// واجهة مجردة لتخزين ملفات التلاوة الصوتية محلياً عبر المنصات (iOS / Android / macOS / Web / Tests)
abstract class AudioOfflineStore {
  bool get supportsPersistentFiles;

  Future<String?> getLocalFilePath(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  );

  Future<bool> hasAyah(String reciterId, int surahNumber, int ayahNumber);

  Future<Uint8List?> readAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  );

  Future<void> saveAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  );

  Future<Map<int, Set<int>>> listDownloadedAyahsByReciter(String reciterId);

  Future<int> getReciterBytes(String reciterId);

  Future<void> deleteSurah(String reciterId, int surahNumber);

  Future<void> deleteReciter(String reciterId);
}

AudioOfflineStore createAudioOfflineStore() => impl.createPlatformAudioStore();

/// مخزن صوتي بالذاكرة (يُستخدم في الاختبارات للتحقق من التحميل والتشغيل الأوفلاين)
class InMemoryAudioOfflineStore implements AudioOfflineStore {
  InMemoryAudioOfflineStore({this.supportsPersistentFiles = true});

  @override
  final bool supportsPersistentFiles;

  final Map<String, Map<int, Map<int, Uint8List>>> _data =
      <String, Map<int, Map<int, Uint8List>>>{};

  @override
  Future<String?> getLocalFilePath(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    final exists = await hasAyah(reciterId, surahNumber, ayahNumber);
    if (!exists) return null;
    final sss = surahNumber.toString().padLeft(3, '0');
    final aaa = ayahNumber.toString().padLeft(3, '0');
    return 'memory://$reciterId/$sss/$aaa.mp3';
  }

  @override
  Future<bool> hasAyah(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    return _data[reciterId]?[surahNumber]?.containsKey(ayahNumber) ?? false;
  }

  @override
  Future<Uint8List?> readAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    final bytes = _data[reciterId]?[surahNumber]?[ayahNumber];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<void> saveAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  ) async {
    final bySurah = _data.putIfAbsent(
      reciterId,
      () => <int, Map<int, Uint8List>>{},
    );
    final byAyah = bySurah.putIfAbsent(surahNumber, () => <int, Uint8List>{});
    byAyah[ayahNumber] = Uint8List.fromList(bytes);
  }

  @override
  Future<Map<int, Set<int>>> listDownloadedAyahsByReciter(
    String reciterId,
  ) async {
    final bySurah = _data[reciterId];
    if (bySurah == null) return <int, Set<int>>{};
    return <int, Set<int>>{
      for (final entry in bySurah.entries)
        if (entry.value.isNotEmpty) entry.key: Set<int>.from(entry.value.keys),
    };
  }

  @override
  Future<int> getReciterBytes(String reciterId) async {
    final bySurah = _data[reciterId];
    if (bySurah == null) return 0;
    var total = 0;
    for (final surahMap in bySurah.values) {
      for (final bytes in surahMap.values) {
        total += bytes.length;
      }
    }
    return total;
  }

  @override
  Future<void> deleteSurah(String reciterId, int surahNumber) async {
    _data[reciterId]?.remove(surahNumber);
  }

  @override
  Future<void> deleteReciter(String reciterId) async {
    _data.remove(reciterId);
  }
}
