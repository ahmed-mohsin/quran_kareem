import 'dart:typed_data';

import 'audio_offline_store.dart';

AudioOfflineStore createPlatformAudioStore() => _WebAudioOfflineStore();

/// على الويب تعتمد التلاوة على البث المباشر وذاكرة المتصفح دون كتابة ملفات على القرص
class _WebAudioOfflineStore implements AudioOfflineStore {
  @override
  bool get supportsPersistentFiles => false;

  @override
  Future<String?> getLocalFilePath(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async => null;

  @override
  Future<bool> hasAyah(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async => false;

  @override
  Future<Uint8List?> readAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async => null;

  @override
  Future<void> saveAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  ) async {}

  @override
  Future<Map<int, Set<int>>> listDownloadedAyahsByReciter(
    String reciterId,
  ) async => const <int, Set<int>>{};

  @override
  Future<int> getReciterBytes(String reciterId) async => 0;

  @override
  Future<void> deleteSurah(String reciterId, int surahNumber) async {}

  @override
  Future<void> deleteReciter(String reciterId) async {}
}
