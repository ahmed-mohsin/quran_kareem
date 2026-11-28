import 'tafsir_offline_store_web.dart'
    if (dart.library.io) 'tafsir_offline_store_io.dart'
    as impl;

/// واجهة مجردة لتخزين كتب التفاسير المضغوطة محلياً عبر المنصات (iOS / Android / macOS / Web / Tests)
abstract class TafsirOfflineStore {
  bool get supportsPersistentFiles;

  Future<Set<String>> listStoredKeys();

  Future<Map<String, String>?> readBook(String key);

  Future<void> writeBook(String key, Map<String, String> entries);

  Future<void> deleteBook(String key);
}

TafsirOfflineStore createTafsirOfflineStore() =>
    impl.createPlatformOfflineStore();

/// مخزن مؤقت بالذاكرة (يُستخدم للويب وللاختبارات دون المساس بقرص الجهاز)
class InMemoryTafsirOfflineStore implements TafsirOfflineStore {
  final Map<String, Map<String, String>> _books =
      <String, Map<String, String>>{};

  @override
  bool get supportsPersistentFiles => false;

  @override
  Future<Set<String>> listStoredKeys() async => Set<String>.from(_books.keys);

  @override
  Future<Map<String, String>?> readBook(String key) async {
    final map = _books[key];
    return map == null ? null : Map<String, String>.from(map);
  }

  @override
  Future<void> writeBook(String key, Map<String, String> entries) async {
    _books[key] = Map<String, String>.from(entries);
  }

  @override
  Future<void> deleteBook(String key) async {
    _books.remove(key);
  }
}
