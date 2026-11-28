import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'tafsir_offline_store.dart';

TafsirOfflineStore createPlatformOfflineStore() => _IoTafsirOfflineStore();

class _IoTafsirOfflineStore implements TafsirOfflineStore {
  Directory? _cachedDir;

  @override
  bool get supportsPersistentFiles => true;

  Future<Directory> _ensureDir() async {
    if (_cachedDir != null) return _cachedDir!;
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory('${supportDir.path}/offline_tafsirs');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedDir = dir;
    return dir;
  }

  Future<File> _fileFor(String key) async {
    final dir = await _ensureDir();
    return File('${dir.path}/$key.json.gz');
  }

  @override
  Future<Set<String>> listStoredKeys() async {
    try {
      final dir = await _ensureDir();
      final keys = <String>{};
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          final name = entity.uri.pathSegments.last;
          if (name.endsWith('.json.gz')) {
            keys.add(name.substring(0, name.length - 8));
          }
        }
      }
      return keys;
    } catch (_) {
      return <String>{};
    }
  }

  @override
  Future<Map<String, String>?> readBook(String key) async {
    try {
      final file = await _fileFor(key);
      if (!await file.exists()) return null;
      final compressed = await file.readAsBytes();
      final decodedJson = utf8.decode(gzip.decode(compressed));
      final rawMap = jsonDecode(decodedJson) as Map<String, dynamic>;
      return <String, String>{
        for (final entry in rawMap.entries) entry.key: '${entry.value}',
      };
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeBook(String key, Map<String, String> entries) async {
    final file = await _fileFor(key);
    final tmpFile = File('${file.path}.tmp');
    final bytes = gzip.encode(utf8.encode(jsonEncode(entries)));
    await tmpFile.writeAsBytes(bytes, flush: true);
    await tmpFile.rename(file.path);
  }

  @override
  Future<void> deleteBook(String key) async {
    try {
      final file = await _fileFor(key);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
