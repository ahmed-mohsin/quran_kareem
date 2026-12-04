import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'audio_offline_store.dart';

AudioOfflineStore createPlatformAudioStore() => _IoAudioOfflineStore();

/// مخزن ملفات MP3 الدائم على أجهزة الموبايل وسطح المكتب (Android / iOS / macOS / Windows / Linux)
class _IoAudioOfflineStore implements AudioOfflineStore {
  Directory? _rootDir;

  @override
  bool get supportsPersistentFiles => true;

  static String _sanitizeSegment(String input) =>
      input.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  Future<Directory> _ensureRootDir() async {
    if (_rootDir != null) return _rootDir!;
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory('${supportDir.path}/offline_audio');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _rootDir = dir;
    return dir;
  }

  Future<Directory> _reciterDir(String reciterId) async {
    final root = await _ensureRootDir();
    return Directory('${root.path}/${_sanitizeSegment(reciterId)}');
  }

  Future<Directory> _surahDir(String reciterId, int surahNumber) async {
    final rDir = await _reciterDir(reciterId);
    final sss = surahNumber.toString().padLeft(3, '0');
    return Directory('${rDir.path}/$sss');
  }

  Future<File> _ayahFile(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    final sDir = await _surahDir(reciterId, surahNumber);
    final aaa = ayahNumber.toString().padLeft(3, '0');
    return File('${sDir.path}/$aaa.mp3');
  }

  @override
  Future<String?> getLocalFilePath(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    try {
      final file = await _ayahFile(reciterId, surahNumber, ayahNumber);
      if (await file.exists()) {
        final len = await file.length();
        if (len > 0) return file.path;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<bool> hasAyah(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    return (await getLocalFilePath(reciterId, surahNumber, ayahNumber)) != null;
  }

  @override
  Future<Uint8List?> readAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
  ) async {
    try {
      final file = await _ayahFile(reciterId, surahNumber, ayahNumber);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> saveAyahBytes(
    String reciterId,
    int surahNumber,
    int ayahNumber,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty) return;
    final file = await _ayahFile(reciterId, surahNumber, ayahNumber);
    final parent = file.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    final tmpFile = File('${file.path}.tmp');
    await tmpFile.writeAsBytes(bytes, flush: true);
    await tmpFile.rename(file.path);
  }

  @override
  Future<Map<int, Set<int>>> listDownloadedAyahsByReciter(
    String reciterId,
  ) async {
    final result = <int, Set<int>>{};
    try {
      final rDir = await _reciterDir(reciterId);
      if (!await rDir.exists()) return result;
      await for (final surahEntity in rDir.list(followLinks: false)) {
        if (surahEntity is! Directory) continue;
        final surahName = surahEntity.uri.pathSegments
            .where((s) => s.isNotEmpty)
            .lastOrNull;
        final surahNum = surahName == null ? null : int.tryParse(surahName);
        if (surahNum == null || surahNum < 1 || surahNum > 114) continue;

        final ayahs = <int>{};
        await for (final fileEntity in surahEntity.list(followLinks: false)) {
          if (fileEntity is! File) continue;
          final fileName = fileEntity.uri.pathSegments.last;
          if (!fileName.endsWith('.mp3')) continue;
          final ayahNum = int.tryParse(
            fileName.substring(0, fileName.length - 4),
          );
          if (ayahNum != null && ayahNum > 0) {
            ayahs.add(ayahNum);
          }
        }
        if (ayahs.isNotEmpty) {
          result[surahNum] = ayahs;
        }
      }
    } catch (_) {}
    return result;
  }

  @override
  Future<int> getReciterBytes(String reciterId) async {
    var total = 0;
    try {
      final rDir = await _reciterDir(reciterId);
      if (!await rDir.exists()) return 0;
      await for (final entity in rDir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File && entity.path.endsWith('.mp3')) {
          total += await entity.length();
        }
      }
    } catch (_) {}
    return total;
  }

  @override
  Future<void> deleteSurah(String reciterId, int surahNumber) async {
    try {
      final sDir = await _surahDir(reciterId, surahNumber);
      if (await sDir.exists()) {
        await sDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  @override
  Future<void> deleteReciter(String reciterId) async {
    try {
      final rDir = await _reciterDir(reciterId);
      if (await rDir.exists()) {
        await rDir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
