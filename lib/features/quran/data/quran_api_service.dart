import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'kids_tafsir_data.dart';
import 'tafsir_offline_manager.dart';

/// مصادر التفسير المتاحة في التطبيق (١٢ تبويباً تغطي التبسيط والأطفال والتدبر وأمهات التفاسير)
enum TafsirSource {
  muyassar(
    shortLabelAr: 'الميسر',
    fullTitleAr: 'التفسير الميسر • مجمع الملك فهد',
    authorAr: 'نخبة من العلماء',
    spa5kSlug: 'ar-tafsir-muyassar',
    estimatedSizeAr: '~٠.٨ م.ب',
    estimatedSizeMb: 0.75,
    autoDownloadOnFirstLaunch: true,
  ),
  mukhtasar(
    shortLabelAr: 'المختصر',
    fullTitleAr: 'المختصر في تفسير القرآن الكريم',
    authorAr: 'مركز تفسير للدراسات القرآنية',
    spa5kSlug: 'ar-tafsir-al-mukhtasar',
    estimatedSizeAr: '~٠.٦ م.ب',
    estimatedSizeMb: 0.57,
    autoDownloadOnFirstLaunch: true,
  ),
  wordMeanings(
    shortLabelAr: 'معاني الكلمات',
    fullTitleAr: 'الميسر في غريب القرآن الكريم',
    authorAr: 'شرح المفردات القرآنية بإيجاز',
    spa5kSlug: 'al-muyassar-fi-al-gharib',
    estimatedSizeAr: '~٠.٤ م.ب',
    estimatedSizeMb: 0.35,
    autoDownloadOnFirstLaunch: true,
  ),
  kids(
    shortLabelAr: 'للأطفال',
    fullTitleAr: 'التفسير المبسط للأطفال والناشئة',
    authorAr: 'شرح مبسط ومعاني الكلمات للناشئة',
    spa5kSlug: null,
    estimatedSizeAr: '~٠.٩ م.ب',
    estimatedSizeMb: 0.92,
  ),
  tadabbur(
    shortLabelAr: 'تدبر وعمل',
    fullTitleAr: 'القرآن تدبر وعمل',
    authorAr: 'الوقفات التدبرية والعمل بالآية',
    spa5kSlug: 'tadabbur-wa-amal',
    estimatedSizeAr: '~١.٦ م.ب',
    estimatedSizeMb: 1.63,
    autoDownloadOnFirstLaunch: true,
  ),
  shaarawy(
    shortLabelAr: 'الشعراوي',
    fullTitleAr: 'خواطر وتفسير الشيخ الشعراوي',
    authorAr: 'الإمام محمد متولي الشعراوي',
    spa5kSlug: null,
    estimatedSizeAr: 'حسب السورة',
    estimatedSizeMb: 25.0,
  ),
  saadi(
    shortLabelAr: 'السعدي',
    fullTitleAr: 'تيسير الكريم الرحمن (تفسير السعدي)',
    authorAr: 'الشيخ عبد الرحمن السعدي',
    spa5kSlug: 'ar-tafseer-al-saddi',
    estimatedSizeAr: '~١.٦ م.ب',
    estimatedSizeMb: 1.62,
    autoDownloadOnFirstLaunch: true,
  ),
  ibnKathir(
    shortLabelAr: 'ابن كثير',
    fullTitleAr: 'تفسير القرآن العظيم (ابن كثير)',
    authorAr: 'الإمام إسماعيل بن كثير',
    spa5kSlug: 'ar-tafsir-ibn-kathir',
    estimatedSizeAr: '~٩.١ م.ب',
    estimatedSizeMb: 9.11,
  ),
  jalalayn(
    shortLabelAr: 'الجلالين',
    fullTitleAr: 'تفسير الجلالين (المحلي والسيوطي)',
    authorAr: 'جلال الدين المحلي والسيوطي',
    spa5kSlug: 'ar-tafsir-al-jalalayn',
    estimatedSizeAr: '~٠.٧ م.ب',
    estimatedSizeMb: 0.71,
    autoDownloadOnFirstLaunch: true,
  ),
  qurtubi(
    shortLabelAr: 'القرطبي',
    fullTitleAr: 'الجامع لأحكام القرآن (القرطبي)',
    authorAr: 'الإمام شمس الدين القرطبي',
    spa5kSlug: 'ar-tafseer-al-qurtubi',
    estimatedSizeAr: '~١٢ م.ب',
    estimatedSizeMb: 12.03,
  ),
  tabari(
    shortLabelAr: 'الطبري',
    fullTitleAr: 'جامع البيان (تفسير الطبري)',
    authorAr: 'الإمام أبو جعفر الطبري',
    spa5kSlug: 'ar-tafsir-al-tabari',
    estimatedSizeAr: '~١٠ م.ب',
    estimatedSizeMb: 10.0,
  ),
  wasit(
    shortLabelAr: 'الوسيط',
    fullTitleAr: 'التفسير الوسيط (الشيخ طنطاوي)',
    authorAr: 'الشيخ محمد سيد طنطاوي',
    spa5kSlug: 'ar-tafsir-al-wasit',
    estimatedSizeAr: '~٤.٥ م.ب',
    estimatedSizeMb: 4.49,
    autoDownloadOnFirstLaunch: true,
  );

  const TafsirSource({
    required this.shortLabelAr,
    required this.fullTitleAr,
    required this.authorAr,
    required this.spa5kSlug,
    required this.estimatedSizeAr,
    required this.estimatedSizeMb,
    this.autoDownloadOnFirstLaunch = false,
  });

  final String shortLabelAr;
  final String fullTitleAr;
  final String authorAr;
  final String? spa5kSlug;
  final String estimatedSizeAr;
  final double estimatedSizeMb;
  final bool autoDownloadOnFirstLaunch;

  bool get supportsFullBookDownload =>
      spa5kSlug != null || this == TafsirSource.kids;
}

/// خدمة جلب التفاسير المعتمدة من:
/// - `github.com/spa5k/tafsir_api` (الميسر، المختصر، معاني الكلمات، تدبر وعمل، السعدي، ابن كثير، الجلالين، القرطبي، الطبري، الوسيط)
/// - `api.quranpedia.net` (تفسير الشيخ الشعراوي - كتاب 18، واحتياطي المختصر - كتاب 503)
/// - `github.com/fawazahmed0/quran-api` (احتياطي التفسير الميسر)
/// - `KidsTafsirData` (تفسير مبسط مدمج للأطفال للسور القصيرة والآيات المأثورة + دمج تلقائي لباقي المصحف)
class QuranApiService {
  QuranApiService._();

  static final QuranApiService instance = QuranApiService._();

  static const String _spa5kJsDelivrBase =
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir';
  static const String _spa5kGithubRawBase =
      'https://raw.githubusercontent.com/spa5k/tafsir_api/main/tafsir';
  static const String _fawazJsDelivrBase =
      'https://cdn.jsdelivr.net/gh/fawazahmed0/quran-api@1';
  static const String _quranpediaBase = 'https://api.quranpedia.net/v1';

  final Map<String, String> _tafsirCache = <String, String>{};

  Future<String?> fetchTafsirMuyassar({
    required int surahNumber,
    required int ayahNumber,
  }) {
    return fetchTafsir(
      source: TafsirSource.muyassar,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
    );
  }

  /// جلب التفسير حسب المصدر المختار مع أولوية النسخة المحفوظة أوفلاين ثم الشبكة
  Future<String?> fetchTafsir({
    required TafsirSource source,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final cacheKey = '${source.name}:$surahNumber:$ayahNumber';
    final cached = _tafsirCache[cacheKey];
    if (cached != null) return cached;

    final offlineText = await TafsirOfflineManager.instance.getOfflineAyah(
      source,
      surahNumber,
      ayahNumber,
    );
    if (offlineText != null && offlineText.isNotEmpty) {
      _tafsirCache[cacheKey] = offlineText;
      return offlineText;
    }

    final String? fetchedText;
    switch (source) {
      case TafsirSource.kids:
        fetchedText = await _fetchKidsSimplifiedTafsir(
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
        );
      case TafsirSource.shaarawy:
        fetchedText = await _fetchFromQuranpediaBook(
          bookId: 18,
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
        );
      default:
        fetchedText = await _fetchFromSpa5k(
          source: source,
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
        );
    }

    if (fetchedText != null && fetchedText.isNotEmpty) {
      _tafsirCache[cacheKey] = fetchedText;
      if (source == TafsirSource.shaarawy) {
        unawaited(
          TafsirOfflineManager.instance.saveSingleAyahOffline(
            source,
            surahNumber,
            ayahNumber,
            fetchedText,
          ),
        );
      }
      return fetchedText;
    }
    return null;
  }

  void clearMemoryCacheFor(TafsirSource source) {
    final prefix = '${source.name}:';
    _tafsirCache.removeWhere((key, _) => key.startsWith(prefix));
  }

  Future<String?> _fetchKidsSimplifiedTafsir({
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final localKidsText = KidsTafsirData.getKidsExplanation(
      surahNumber,
      ayahNumber,
    );
    if (localKidsText != null) return localKidsText;

    // لباقي آيات المصحف: نجمع المعنى المختصر السهل + معاني الكلمات الصعبة في بطاقة مبسطة
    final results = await Future.wait<String?>([
      fetchTafsir(
        source: TafsirSource.mukhtasar,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      ),
      fetchTafsir(
        source: TafsirSource.wordMeanings,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      ),
    ]);

    final mukhtasar = results[0];
    final words = results[1];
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

  Future<String?> _fetchFromQuranpediaBook({
    required int bookId,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    try {
      final uri = Uri.parse(
        '$_quranpediaBase/ayah/$surahNumber/$ayahNumber/book/$bookId',
      );
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final contentList = json['content'] as List<dynamic>?;
      if (contentList == null || contentList.isEmpty) return null;

      final blocks = <String>[];
      for (final item in contentList) {
        if (item is Map<String, dynamic>) {
          final raw = item['text'] as String?;
          if (raw != null) {
            final cleaned = cleanTafsirHtml(raw);
            if (cleaned.isNotEmpty) blocks.add(cleaned);
          }
        }
      }
      if (blocks.isEmpty) return null;
      return blocks.join('\n\n');
    } catch (_) {
      return null;
    }
  }

  Future<String?> _fetchFromSpa5k({
    required TafsirSource source,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final slug = source.spa5kSlug;
    final candidateUrls = <String>[
      if (slug != null)
        '$_spa5kJsDelivrBase/$slug/$surahNumber/$ayahNumber.json',
      if (slug != null)
        '$_spa5kGithubRawBase/$slug/$surahNumber/$ayahNumber.json',
      if (source == TafsirSource.muyassar)
        '$_fawazJsDelivrBase/editions/ara-kingfahadquranc/$surahNumber/$ayahNumber.min.json',
    ];

    for (final url in candidateUrls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final json = jsonDecode(response.body) as Map<String, dynamic>;
          final raw = json['text'] as String?;
          if (raw != null) {
            final cleaned = cleanTafsirHtml(raw);
            if (cleaned.isNotEmpty) return cleaned;
          }
        }
      } catch (_) {
        // نجرب المصدر البديل عند تعذر الوصول
      }
    }

    // بديل احتياطي لكتاب المختصر في التفسير من Quranpedia
    if (source == TafsirSource.mukhtasar) {
      return _fetchFromQuranpediaBook(
        bookId: 503,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      );
    }

    return null;
  }

  /// تنظيف وسوم HTML والرموز الخاصة من نصوص التفاسير لتظهر بشكل مقروء ومرتب
  static String cleanTafsirHtml(String raw) {
    var text = raw.replaceAll('\r', '');
    text = text.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    text = text.replaceAll(
      RegExp(r'</(p|div|li|h[1-6])>', caseSensitive: false),
      '\n',
    );
    text = text.replaceAll(RegExp(r'<[^>]*>'), '');

    text = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&laquo;', '«')
        .replaceAll('&raquo;', '»')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');

    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
      final code = int.tryParse(match.group(1)!);
      return code != null ? String.fromCharCode(code) : match.group(0)!;
    });
    text = text.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (match) {
      final code = int.tryParse(match.group(1)!, radix: 16);
      return code != null ? String.fromCharCode(code) : match.group(0)!;
    });

    text = text.replaceAll(RegExp(r'[ \t]+\n'), '\n');
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return text.trim();
  }
}
