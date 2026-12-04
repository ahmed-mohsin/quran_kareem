import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'quran_search_engine.dart';
import 'sample_mushaf_pages.dart';
import 'surah_index_data.dart';

/// نتيجة بحث في آيات المصحف الشريف
@immutable
class AyahSearchResult {
  const AyahSearchResult({
    required this.pageNumber,
    required this.surahNumber,
    required this.surahName,
    required this.ayah,
  });

  final int pageNumber;
  final int surahNumber;
  final String surahName;
  final AyahItem ayah;
}

/// مستودع القرآن الكريم الكامل (٦٠٤ صفحة • ١١٤ سورة • ٦٢٣٦ آية)
/// يعتمد على قاعدة بيانات `fawazahmed0/quran-api` المدمجة محلياً للعمل بدون إنترنت.
class QuranRepository extends ChangeNotifier {
  QuranRepository._();

  static final QuranRepository instance = QuranRepository._();

  static const String assetPath = 'assets/quran/quran_mushaf_604.json';

  final Map<int, MushafPageData> _pagesByNumber = <int, MushafPageData>{};
  final List<AyahSearchResult> _flatAyahs = <AyahSearchResult>[];
  final Map<String, int> _flatIndexByKey = <String, int>{};
  final QuranSearchEngine _searchEngine = QuranSearchEngine();
  Future<void>? _loadFuture;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  int get loadedPagesCount => _pagesByNumber.length;

  int get indexedAyahsCount => _searchEngine.indexedCount;

  /// تحميل جميع صفحات المصحف (٦٠٤ صفحة) مرة واحدة عند بدء التشغيل
  Future<void> ensureLoaded() {
    if (_isLoaded) return Future.value();
    return _loadFuture ??= _loadFromBundle();
  }

  Future<void> _loadFromBundle() async {
    try {
      final rawJson = await rootBundle.loadString(assetPath, cache: false);
      loadFromJsonString(rawJson);
    } catch (_) {
      _loadFuture = null;
    }
  }

  /// تحليل ملف JSON وبناء الصفحات الـ ٦٠٤ في الذاكرة
  void loadFromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawPages = decoded['pages'] as List<dynamic>;

    _pagesByNumber.clear();
    _flatAyahs.clear();
    _flatIndexByKey.clear();
    for (final item in rawPages) {
      final map = item as Map<String, dynamic>;
      final pageNumber = map['p'] as int;
      final juzNumber = map['j'] as int;
      final hizbNumber = map['h'] as int;
      final rawSections = map['s'] as List<dynamic>;

      final sections = <MushafPageSection>[];
      for (final rawSection in rawSections) {
        final sMap = rawSection as Map<String, dynamic>;
        final surahNum = sMap['c'] as int;
        final surahMeta = SurahIndexData.allSurahs[surahNum - 1];
        final rawVerses = sMap['v'] as List<dynamic>;

        final verses = <AyahItem>[
          for (final rawVerse in rawVerses)
            AyahItem(
              surahNumber: surahNum,
              number: (rawVerse as List<dynamic>)[0] as int,
              text: rawVerse[1] as String,
              isSajda: rawVerse.length > 2 && rawVerse[2] == true,
            ),
        ];

        sections.add(
          MushafPageSection(
            surahNumber: surahNum,
            surahName: surahMeta.fullNameAr,
            showSurahHeader: sMap['hd'] == true,
            showBasmalah: sMap['b'] == true,
            verses: verses,
          ),
        );
      }

      _pagesByNumber[pageNumber] = MushafPageData(
        pageNumber: pageNumber,
        juzNumber: juzNumber,
        hizbNumber: hizbNumber,
        sections: sections,
      );
    }

    for (
      int page = 1;
      page <= SampleMushafRepository.totalMushafPages;
      page++
    ) {
      final pageData = _pagesByNumber[page];
      if (pageData == null) continue;
      for (final section in pageData.sections) {
        for (final ayah in section.verses) {
          final key = '${section.surahNumber}:${ayah.number}';
          _flatIndexByKey[key] = _flatAyahs.length;
          _flatAyahs.add(
            AyahSearchResult(
              pageNumber: page,
              surahNumber: section.surahNumber,
              surahName: section.surahName,
              ayah: ayah,
            ),
          );
        }
      }
    }

    _searchEngine.buildIndex(_flatAyahs);
    _isLoaded =
        _pagesByNumber.length == SampleMushafRepository.totalMushafPages;
    notifyListeners();
  }

  /// إرجاع بيانات الصفحة من قاعدة البيانات الكاملة أو من البذور المبدئية أثناء التحميل اللحظي
  MushafPageData getPage(int pageNumber) {
    final clamped = pageNumber.clamp(
      1,
      SampleMushafRepository.totalMushafPages,
    );
    return _pagesByNumber[clamped] ??
        SampleMushafRepository.fallbackPage(clamped);
  }

  /// إرجاع بيانات آية محددة بالضبط عبر كامل المصحف (أو صفحات البذور المبدئية)
  AyahSearchResult? getAyah(int surahNumber, int ayahNumber) {
    final key = '$surahNumber:$ayahNumber';
    if (_flatAyahs.isNotEmpty) {
      final idx = _flatIndexByKey[key];
      if (idx == null) return null;
      return _flatAyahs[idx];
    }

    for (final page in const [1, 2]) {
      final pageData = SampleMushafRepository.fallbackPage(page);
      for (final section in pageData.sections) {
        if (section.surahNumber != surahNumber) continue;
        for (final ayah in section.verses) {
          if (ayah.number == ayahNumber) {
            return AyahSearchResult(
              pageNumber: page,
              surahNumber: section.surahNumber,
              surahName: section.surahName,
              ayah: ayah,
            );
          }
        }
      }
    }
    return null;
  }

  /// إرجاع الآية السابقة أو التالية بالنسبة لآية محددة عبر كامل المصحف (أو صفحات البذور المبدئية)
  AyahSearchResult? getAdjacentAyah({
    required int surahNumber,
    required int ayahNumber,
    required int delta,
  }) {
    final key = '$surahNumber:$ayahNumber';
    if (_flatAyahs.isNotEmpty) {
      final idx = _flatIndexByKey[key];
      if (idx == null) return null;
      final targetIdx = idx + delta;
      if (targetIdx < 0 || targetIdx >= _flatAyahs.length) return null;
      return _flatAyahs[targetIdx];
    }

    final fallbackAyahs = <AyahSearchResult>[];
    for (final page in const [1, 2]) {
      final pageData = SampleMushafRepository.fallbackPage(page);
      for (final section in pageData.sections) {
        for (final ayah in section.verses) {
          fallbackAyahs.add(
            AyahSearchResult(
              pageNumber: page,
              surahNumber: section.surahNumber,
              surahName: section.surahName,
              ayah: ayah,
            ),
          );
        }
      }
    }

    final idx = fallbackAyahs.indexWhere(
      (item) =>
          item.surahNumber == surahNumber && item.ayah.number == ayahNumber,
    );
    if (idx == -1) return null;
    final targetIdx = idx + delta;
    if (targetIdx < 0 || targetIdx >= fallbackAyahs.length) return null;
    return fallbackAyahs[targetIdx];
  }

  /// البحث الشامل بالكلمة أو العبارة في جميع آيات المصحف الشريف (٦٢٣٦ آية) مع إحصائيات السور والتصفية
  QuranSearchResponse searchQuran(
    String query, {
    int? surahNumber,
    bool exactWordOnly = false,
    int? limit,
  }) {
    if (!_searchEngine.isReady && _flatAyahs.isEmpty) {
      // في حال البحث اللحظي قبل اكتمال تحميل JSON نبحث في صفحات البذور المبدئية
      final fallbackEngine = QuranSearchEngine();
      final fallbackAyahs = <AyahSearchResult>[];
      for (final page in const [1, 2]) {
        final pageData = SampleMushafRepository.fallbackPage(page);
        for (final section in pageData.sections) {
          for (final ayah in section.verses) {
            fallbackAyahs.add(
              AyahSearchResult(
                pageNumber: page,
                surahNumber: section.surahNumber,
                surahName: section.surahName,
                ayah: ayah,
              ),
            );
          }
        }
      }
      fallbackEngine.buildIndex(fallbackAyahs);
      return fallbackEngine.search(
        query,
        surahNumber: surahNumber,
        exactWordOnly: exactWordOnly,
        limit: limit,
      );
    }

    return _searchEngine.search(
      query,
      surahNumber: surahNumber,
      exactWordOnly: exactWordOnly,
      limit: limit,
    );
  }

  /// البحث النصي المرن في جميع آيات القرآن الكريم (٦٢٣٦ آية)
  List<AyahSearchResult> searchAyahs(String query, {int limit = 40}) {
    return searchQuran(
      query,
      limit: limit,
    ).hits.map((hit) => hit.entry).toList(growable: false);
  }
}
