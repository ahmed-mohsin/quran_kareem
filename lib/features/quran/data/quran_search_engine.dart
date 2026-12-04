import 'package:flutter/foundation.dart';

import 'quran_repository.dart';
import 'surah_index_data.dart';

/// نطاق تطابق داخل النص العثماني الأصلي للآية لإبراز الكلمات المطابقة دون كسر التشكيل
@immutable
class TextMatchRange {
  const TextMatchRange({required this.start, required this.end});

  final int start;
  final int end;
}

/// درجة تطابق الآية مع عبارة البحث
enum QuranSearchMatchKind {
  /// تطابق كامل لحدود الكلمة أو العبارة
  exactWordOrPhrase,

  /// تطابق جزئي (العبارة جزء من كلمة أو كلمات متجاورة)
  substring,

  /// وجود جميع كلمات البحث متفرقة داخل نفس الآية
  allWords,
}

/// نتيجة بحث غنية تحتوي على بيانات الآية ونوع التطابق ومواضع الإبراز
@immutable
class QuranSearchHit {
  const QuranSearchHit({
    required this.entry,
    required this.matchKind,
    this.highlightRanges = const <TextMatchRange>[],
  });

  final AyahSearchResult entry;
  final QuranSearchMatchKind matchKind;
  final List<TextMatchRange> highlightRanges;

  int get pageNumber => entry.pageNumber;
  int get surahNumber => entry.surahNumber;
  String get surahName => entry.surahName;
  int get juzNumber => SurahIndexData.juzForPage(entry.pageNumber);
}

/// إحصائية عدد النتائج في سورة محددة للتصفية السريعة
@immutable
class SurahMatchCount {
  const SurahMatchCount({
    required this.surahNumber,
    required this.surahName,
    required this.count,
  });

  final int surahNumber;
  final String surahName;
  final int count;
}

/// استجابة محرك البحث الشاملة في المصحف الشريف
@immutable
class QuranSearchResponse {
  const QuranSearchResponse({
    required this.query,
    required this.normalizedQuery,
    required this.hits,
    required this.totalMatches,
    required this.surahBreakdown,
  });

  static const QuranSearchResponse empty = QuranSearchResponse(
    query: '',
    normalizedQuery: '',
    hits: <QuranSearchHit>[],
    totalMatches: 0,
    surahBreakdown: <SurahMatchCount>[],
  );

  final String query;
  final String normalizedQuery;
  final List<QuranSearchHit> hits;
  final int totalMatches;
  final List<SurahMatchCount> surahBreakdown;

  int get matchedSurahsCount => surahBreakdown.length;
}

/// تمثيل نص مطبّع مع خريطة مؤشرات تعيد كل حرف إلى نطاقه الأصلي في الرسم العثماني
class _MappedNormalizedText {
  const _MappedNormalizedText({
    required this.text,
    required this.origStarts,
    required this.origEnds,
  });

  final String text;
  final List<int> origStarts;
  final List<int> origEnds;
}

/// فهرس خفيف ومُجهز مسبقاً لآية واحدة للبحث اللحظي عبر ٦٢٣٦ آية
class _IndexedAyah {
  const _IndexedAyah({
    required this.entry,
    required this.imlai,
    required this.compact,
  });

  final AyahSearchResult entry;
  final String imlai;
  final String compact;
}

/// محرك بحث قرآني متقدم يدعم الرسم العثماني والإملائي وتجاهل التشكيل والهمزات وإبراز النتائج بدقة
class QuranSearchEngine {
  final List<_IndexedAyah> _index = <_IndexedAyah>[];

  bool get isReady => _index.isNotEmpty;

  int get indexedCount => _index.length;

  /// بناء فهرس البحث المزدوج (الإملائي + العثماني المجرد) لجميع آيات المصحف مرة واحدة
  void buildIndex(List<AyahSearchResult> ayahs) {
    _index.clear();
    for (final entry in ayahs) {
      final forms = _normalizeQuranForms(entry.ayah.text, trackSpans: false);
      _index.add(
        _IndexedAyah(
          entry: entry,
          imlai: forms.imlai.text,
          compact: forms.compact.text,
        ),
      );
    }
  }

  /// تطبيع استعلام المستخدم للبحث المرن في آيات المصحف
  static String normalizeQuery(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return '';
    return _normalizeQuranForms(trimmed, trackSpans: false).imlai.text;
  }

  /// البحث الشامل بالكلمة أو العبارة في كامل المصحف أو داخل سورة محددة
  QuranSearchResponse search(
    String rawQuery, {
    int? surahNumber,
    bool exactWordOnly = false,
    int? limit,
  }) {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return QuranSearchResponse.empty;

    final queryForms = _normalizeQuranForms(trimmed, trackSpans: false);
    final normalizedImlai = queryForms.imlai.text;
    final normalizedCompact = queryForms.compact.text;
    if (normalizedImlai.isEmpty && normalizedCompact.isEmpty) {
      return QuranSearchResponse.empty;
    }

    final primaryQuery = normalizedImlai.isNotEmpty
        ? normalizedImlai
        : normalizedCompact;
    final queryWords = primaryQuery
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList(growable: false);
    final compactWords = normalizedCompact
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList(growable: false);

    final exactHits = <QuranSearchHit>[];
    final substringHits = <QuranSearchHit>[];
    final allWordsHits = <QuranSearchHit>[];
    final surahCounts = <int, int>{};
    final surahNames = <int, String>{};

    for (final item in _index) {
      final matchKind = _matchIndexedAyah(
        item: item,
        imlaiQuery: primaryQuery,
        compactQuery: normalizedCompact,
        imlaiWords: queryWords,
        compactWords: compactWords,
        exactWordOnly: exactWordOnly,
      );
      if (matchKind == null) continue;

      final sNum = item.entry.surahNumber;
      surahCounts[sNum] = (surahCounts[sNum] ?? 0) + 1;
      surahNames[sNum] = item.entry.surahName;

      if (surahNumber != null && sNum != surahNumber) continue;

      final hit = QuranSearchHit(entry: item.entry, matchKind: matchKind);
      switch (matchKind) {
        case QuranSearchMatchKind.exactWordOrPhrase:
          exactHits.add(hit);
        case QuranSearchMatchKind.substring:
          substringHits.add(hit);
        case QuranSearchMatchKind.allWords:
          allWordsHits.add(hit);
      }
    }

    final combined = <QuranSearchHit>[
      ...exactHits,
      ...substringHits,
      ...allWordsHits,
    ];
    final total = combined.length;
    final limitedHits = limit != null && combined.length > limit
        ? combined.sublist(0, limit)
        : combined;

    final breakdown = <SurahMatchCount>[
      for (final entry in surahCounts.entries)
        SurahMatchCount(
          surahNumber: entry.key,
          surahName: surahNames[entry.key]!,
          count: entry.value,
        ),
    ]..sort((a, b) => a.surahNumber.compareTo(b.surahNumber));

    return QuranSearchResponse(
      query: trimmed,
      normalizedQuery: primaryQuery,
      hits: limitedHits,
      totalMatches: total,
      surahBreakdown: breakdown,
    );
  }

  QuranSearchMatchKind? _matchIndexedAyah({
    required _IndexedAyah item,
    required String imlaiQuery,
    required String compactQuery,
    required List<String> imlaiWords,
    required List<String> compactWords,
    required bool exactWordOnly,
  }) {
    // 1. فحص التطابق التام لحدود الكلمة أو العبارة في الإملائي أو العثماني
    if (_containsWholePhrase(item.imlai, imlaiQuery) ||
        (compactQuery.isNotEmpty &&
            _containsWholePhrase(item.compact, compactQuery))) {
      return QuranSearchMatchKind.exactWordOrPhrase;
    }

    if (exactWordOnly) {
      // في وضع "كلمة مطابقة تماماً" عند وجود أكثر من كلمة: نقبل وجود كل الكلمات بحدود كاملة داخل الآية
      if (imlaiWords.length > 1 &&
          _containsAllWords(
            item: item,
            imlaiWords: imlaiWords,
            compactWords: compactWords,
            wholeWordOnly: true,
          )) {
        return QuranSearchMatchKind.allWords;
      }
      return null;
    }

    // 2. فحص التطابق الجزئي المتجاور (مثل البحث بـ "رحم" لإيجاد "الرحمن" و"الرحيم")
    if (item.imlai.contains(imlaiQuery) ||
        (compactQuery.isNotEmpty && item.compact.contains(compactQuery))) {
      return QuranSearchMatchKind.substring;
    }

    // 3. عند كتابة عدة كلمات: إيجاد الآيات التي تضم جميع الكلمات (ولو اختلط الإملائي بالعثماني أو تباعدت الكلمات)
    if (imlaiWords.length > 1 &&
        _containsAllWords(
          item: item,
          imlaiWords: imlaiWords,
          compactWords: compactWords,
          wholeWordOnly: false,
        )) {
      return QuranSearchMatchKind.allWords;
    }

    return null;
  }

  static bool _containsWholePhrase(String haystack, String needle) {
    if (needle.isEmpty) return false;
    int offset = 0;
    while (true) {
      final idx = haystack.indexOf(needle, offset);
      if (idx == -1) return false;
      final beforeOk = idx == 0 || haystack.codeUnitAt(idx - 1) == 0x20;
      final end = idx + needle.length;
      final afterOk = end == haystack.length || haystack.codeUnitAt(end) == 0x20;
      if (beforeOk && afterOk) return true;
      offset = idx + 1;
    }
  }

  static bool _containsAllWords({
    required _IndexedAyah item,
    required List<String> imlaiWords,
    required List<String> compactWords,
    required bool wholeWordOnly,
  }) {
    for (int i = 0; i < imlaiWords.length; i++) {
      final wImlai = imlaiWords[i];
      final wCompact = i < compactWords.length ? compactWords[i] : wImlai;
      final matched = wholeWordOnly
          ? (_containsWholePhrase(item.imlai, wImlai) ||
                _containsWholePhrase(item.compact, wCompact))
          : (item.imlai.contains(wImlai) || item.compact.contains(wCompact));
      if (!matched) return false;
    }
    return true;
  }

  /// استخراج نطاقات الإبراز الدقيقة داخل النص العثماني الأصلي للآية
  static List<TextMatchRange> findHighlightRanges(
    String originalText,
    String rawQuery, {
    bool exactWordOnly = false,
  }) {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty || originalText.isEmpty) {
      return const <TextMatchRange>[];
    }

    final queryForms = _normalizeQuranForms(trimmed, trackSpans: false);
    final imlaiQuery = queryForms.imlai.text;
    final compactQuery = queryForms.compact.text;
    if (imlaiQuery.isEmpty && compactQuery.isEmpty) {
      return const <TextMatchRange>[];
    }

    final forms = _normalizeQuranForms(originalText, trackSpans: true);
    final ranges = <TextMatchRange>[];

    // 1. محاولة الإبراز المباشر للعبارة الكاملة في الإملائي ثم العثماني
    if (imlaiQuery.isNotEmpty) {
      _collectRangesForNeedle(
        mapped: forms.imlai,
        needle: imlaiQuery,
        wholeWordOnly: exactWordOnly,
        out: ranges,
      );
    }
    if (ranges.isEmpty && compactQuery.isNotEmpty) {
      _collectRangesForNeedle(
        mapped: forms.compact,
        needle: compactQuery,
        wholeWordOnly: exactWordOnly,
        out: ranges,
      );
    }

    // 2. إن كانت العبارة متعددة الكلمات ولم تتجاور حرفياً، نبرز كل كلمة مطابقة داخل الآية
    if (ranges.isEmpty) {
      final imlaiWords = imlaiQuery
          .split(' ')
          .where((w) => w.isNotEmpty)
          .toList(growable: false);
      final compactWords = compactQuery
          .split(' ')
          .where((w) => w.isNotEmpty)
          .toList(growable: false);
      if (imlaiWords.length > 1) {
        for (int i = 0; i < imlaiWords.length; i++) {
          final before = ranges.length;
          _collectRangesForNeedle(
            mapped: forms.imlai,
            needle: imlaiWords[i],
            wholeWordOnly: exactWordOnly,
            out: ranges,
          );
          if (ranges.length == before && i < compactWords.length) {
            _collectRangesForNeedle(
              mapped: forms.compact,
              needle: compactWords[i],
              wholeWordOnly: exactWordOnly,
              out: ranges,
            );
          }
        }
      }
    }

    return _mergeOverlappingRanges(ranges, originalText.length);
  }

  static void _collectRangesForNeedle({
    required _MappedNormalizedText mapped,
    required String needle,
    required bool wholeWordOnly,
    required List<TextMatchRange> out,
  }) {
    if (needle.isEmpty) return;
    final text = mapped.text;
    int offset = 0;
    while (offset <= text.length - needle.length) {
      final idx = text.indexOf(needle, offset);
      if (idx == -1) break;
      final end = idx + needle.length;
      if (wholeWordOnly) {
        final beforeOk = idx == 0 || text.codeUnitAt(idx - 1) == 0x20;
        final afterOk = end == text.length || text.codeUnitAt(end) == 0x20;
        if (!beforeOk || !afterOk) {
          offset = idx + 1;
          continue;
        }
      }

      if (idx < mapped.origStarts.length && end - 1 < mapped.origEnds.length) {
        final origStart = mapped.origStarts[idx];
        final origEnd = mapped.origEnds[end - 1];
        if (origStart >= 0 && origEnd > origStart) {
          out.add(TextMatchRange(start: origStart, end: origEnd));
        }
      }
      offset = end;
    }
  }

  static List<TextMatchRange> _mergeOverlappingRanges(
    List<TextMatchRange> ranges,
    int textLength,
  ) {
    if (ranges.isEmpty) return const <TextMatchRange>[];
    final sorted = List<TextMatchRange>.from(ranges)
      ..sort((a, b) => a.start.compareTo(b.start));
    final merged = <TextMatchRange>[];
    for (final range in sorted) {
      final start = range.start.clamp(0, textLength);
      final end = range.end.clamp(0, textLength);
      if (end <= start) continue;
      if (merged.isEmpty || start > merged.last.end) {
        merged.add(TextMatchRange(start: start, end: end));
      } else if (end > merged.last.end) {
        merged[merged.length - 1] = TextMatchRange(
          start: merged.last.start,
          end: end,
        );
      }
    }
    return merged;
  }

  // ===========================================================================
  // التطبيع المزدوج للرسم العثماني (الإملائي + العثماني المجرد) مع تتبع المؤشرات
  // ===========================================================================

  static ({_MappedNormalizedText imlai, _MappedNormalizedText compact})
  _normalizeQuranForms(String input, {required bool trackSpans}) {
    final imlaiBuf = StringBuffer();
    final compactBuf = StringBuffer();
    final imlaiStarts = trackSpans ? <int>[] : const <int>[];
    final imlaiEnds = trackSpans ? <int>[] : const <int>[];
    final compactStarts = trackSpans ? <int>[] : const <int>[];
    final compactEnds = trackSpans ? <int>[] : const <int>[];

    final len = input.length;
    int pos = 0;

    while (pos < len) {
      while (pos < len && _isWhitespace(input.codeUnitAt(pos))) {
        pos++;
      }
      if (pos >= len) break;

      final tokenStart = pos;
      while (pos < len && !_isWhitespace(input.codeUnitAt(pos))) {
        pos++;
      }
      final tokenEnd = pos;

      final compactWord = _normalizeWordCompact(
        input,
        tokenStart,
        tokenEnd,
        trackSpans: trackSpans,
      );
      if (compactWord.text.isEmpty) {
        // تجاهل العلامات المستقلة مثل علامة بداية الحزب (۞) حتى لا تكسر تطابق العبارات
        continue;
      }

      if (compactBuf.isNotEmpty) {
        compactBuf.write(' ');
        if (trackSpans) {
          compactStarts.add(tokenStart);
          compactEnds.add(tokenStart);
        }
      }
      compactBuf.write(compactWord.text);
      if (trackSpans) {
        compactStarts.addAll(compactWord.origStarts);
        compactEnds.addAll(compactWord.origEnds);
      }

      final imlaiWord = _isSilentAlifWord(compactWord.text)
          ? compactWord
          : _normalizeWordImlai(
              input,
              tokenStart,
              tokenEnd,
              trackSpans: trackSpans,
            );
      if (imlaiWord.text.isNotEmpty) {
        if (imlaiBuf.isNotEmpty) {
          imlaiBuf.write(' ');
          if (trackSpans) {
            imlaiStarts.add(tokenStart);
            imlaiEnds.add(tokenStart);
          }
        }
        imlaiBuf.write(imlaiWord.text);
        if (trackSpans) {
          imlaiStarts.addAll(imlaiWord.origStarts);
          imlaiEnds.addAll(imlaiWord.origEnds);
        }
      }
    }

    return (
      imlai: _MappedNormalizedText(
        text: imlaiBuf.toString(),
        origStarts: imlaiStarts,
        origEnds: imlaiEnds,
      ),
      compact: _MappedNormalizedText(
        text: compactBuf.toString(),
        origStarts: compactStarts,
        origEnds: compactEnds,
      ),
    );
  }

  /// كلمات عربية مشهورة تُنطق فيها الألف الخنجرية في الرسم العثماني لكنها لا تُكتب بالألف في الرسم الإملائي
  static bool _isSilentAlifWord(String compactWord) {
    if (_silentAlifWords.contains(compactWord)) return true;
    if (compactWord.length > 2) {
      final first = compactWord.codeUnitAt(0);
      // سوابق شائعة: و، ف، ب، ل، ك
      if (first == 0x0648 ||
          first == 0x0641 ||
          first == 0x0628 ||
          first == 0x0644 ||
          first == 0x0643) {
        final rest = compactWord.substring(1);
        if (_silentAlifWords.contains(rest)) return true;
        if (rest.length > 2 &&
            (rest.codeUnitAt(0) == 0x0643 || rest.codeUnitAt(0) == 0x0644) &&
            _silentAlifWords.contains(rest.substring(1))) {
          return true;
        }
      }
    }
    return false;
  }

  static const Set<String> _silentAlifWords = <String>{
    'ذلك',
    'ذلكم',
    'ذلكما',
    'ذلكن',
    'كذلك',
    'هذا',
    'هذه',
    'هذان',
    'هذين',
    'هولاء',
    'هكذا',
    'ههنا',
    'اوليك',
    'اوليكم',
    'لكن',
    'لكنه',
    'لكنها',
    'لكنهم',
    'لكنا',
    'لكنما',
    'لكنكم',
    'لكني',
    'اله',
    'الهك',
    'الهكم',
    'الهنا',
    'الهه',
    'الهين',
    'الها',
    'الرحمن',
    'رحمن',
    'للرحمن',
  };

  /// تطبيع الكلمة بحذف الألف الخنجرية والتشكيل وعلامات الوقف (يطابق الرسم العثماني المجرد)
  static _MappedNormalizedText _normalizeWordCompact(
    String input,
    int start,
    int end, {
    required bool trackSpans,
  }) {
    final buf = StringBuffer();
    final starts = trackSpans ? <int>[] : const <int>[];
    final ends = trackSpans ? <int>[] : const <int>[];

    int i = start;
    while (i < end) {
      final cp = input.codeUnitAt(i);
      if (_isIgnorableMark(cp) ||
          cp == 0x0670 ||
          cp == 0x06E5 ||
          cp == 0x06E6) {
        i++;
        continue;
      }

      // استهلاك جميع علامات التشكيل اللاحقة لهذا الحرف لعدم فصلها عن الحرف في الإبراز
      int clusterEnd = i + 1;
      while (clusterEnd < end &&
          (_isIgnorableMark(input.codeUnitAt(clusterEnd)) ||
              input.codeUnitAt(clusterEnd) == 0x0670 ||
              input.codeUnitAt(clusterEnd) == 0x06E5 ||
              input.codeUnitAt(clusterEnd) == 0x06E6)) {
        clusterEnd++;
      }

      // دمج (ء + ا) مثل (ءَامَنُوا -> امنوا، ٱلۡءَاخِرَةِ -> الاخره)
      if (cp == 0x0621 && clusterEnd < end) {
        final nextCp = input.codeUnitAt(clusterEnd);
        if (_isAlifVariant(nextCp)) {
          int nextClusterEnd = clusterEnd + 1;
          while (nextClusterEnd < end &&
              (_isIgnorableMark(input.codeUnitAt(nextClusterEnd)) ||
                  input.codeUnitAt(nextClusterEnd) == 0x0670 ||
                  input.codeUnitAt(nextClusterEnd) == 0x06E5 ||
                  input.codeUnitAt(nextClusterEnd) == 0x06E6)) {
            nextClusterEnd++;
          }
          buf.write('ا');
          if (trackSpans) {
            starts.add(i);
            ends.add(nextClusterEnd);
          }
          i = nextClusterEnd;
          continue;
        }
      }

      final mapped = _mapBaseChar(cp);
      if (mapped != null) {
        buf.write(mapped);
        if (trackSpans) {
          starts.add(i);
          ends.add(clusterEnd);
        }
      }
      i = clusterEnd;
    }

    return _MappedNormalizedText(
      text: buf.toString(),
      origStarts: starts,
      origEnds: ends,
    );
  }

  /// تطبيع الكلمة إلى الرسم الإملائي القياسي الذي يكتبه المستخدم على لوحة المفاتيح
  static _MappedNormalizedText _normalizeWordImlai(
    String input,
    int start,
    int end, {
    required bool trackSpans,
  }) {
    final buf = StringBuffer();
    final starts = trackSpans ? <int>[] : const <int>[];
    final ends = trackSpans ? <int>[] : const <int>[];

    void emit(String ch, int origStart, int origEnd) {
      buf.write(ch);
      if (trackSpans) {
        starts.add(origStart);
        ends.add(origEnd);
      }
    }

    int i = start;
    bool isWordStart = true;

    while (i < end) {
      final cp = input.codeUnitAt(i);
      if (_isIgnorableMark(cp) || cp == 0x06E6) {
        i++;
        continue;
      }

      // الواو الصغيرة (ۥ) داخل الكلمة مثل (دَاوُۥدُ -> داوود)
      if (cp == 0x06E5) {
        if (_hasFollowingArabicLetter(input, i + 1, end)) {
          emit('و', i, i + 1);
        }
        i++;
        continue;
      }

      // الألف الخنجرية (ٰ) إن وردت مستقلة
      if (cp == 0x0670) {
        emit('ا', i, i + 1);
        i++;
        continue;
      }

      // فحص التشكيل الملتصق بهذا الحرف
      int clusterEnd = i + 1;
      bool hasDaggerAlif = false;
      bool hasKasra = false;
      bool hasDamma = false;
      while (clusterEnd < end) {
        final m = input.codeUnitAt(clusterEnd);
        if (m == 0x0670) {
          hasDaggerAlif = true;
          clusterEnd++;
        } else if (m == 0x0650) {
          hasKasra = true;
          clusterEnd++;
        } else if (m == 0x064F) {
          hasDamma = true;
          clusterEnd++;
        } else if (_isIgnorableMark(m) || m == 0x06E6) {
          clusterEnd++;
        } else {
          break;
        }
      }

      final hasMoreLetters = _hasFollowingArabicLetter(input, clusterEnd, end);

      // 1. نداء (يَٰ...) في بداية الكلمة مثل (يَٰٓأَيُّهَا -> يا ايها، يَٰمُوسَىٰ -> يا موسي، يَٰقَوۡمِ -> يا قوم)
      if (isWordStart && cp == 0x064A && hasDaggerAlif && hasMoreLetters) {
        emit('ي', i, clusterEnd);
        emit('ا', i, clusterEnd);
        emit(' ', clusterEnd, clusterEnd);
        i = clusterEnd;
        isWordStart = false;
        continue;
      }

      // 2. (وٰ) المتبوعة بـ ة أو ا مثل (ٱلصَّلَوٰةَ -> الصلاه، ٱلزَّكَوٰةَ -> الزكاه، ٱلۡحَيَوٰةَ -> الحياه، ٱلرِّبَوٰا۟ -> الربا)
      if (cp == 0x0648 && hasDaggerAlif && clusterEnd < end) {
        final nextCp = input.codeUnitAt(clusterEnd);
        if (nextCp == 0x0629) {
          emit('ا', i, clusterEnd);
          i = clusterEnd;
          isWordStart = false;
          continue;
        }
        if (nextCp == 0x0627) {
          int afterAlif = clusterEnd + 1;
          while (afterAlif < end && _isIgnorableMark(input.codeUnitAt(afterAlif))) {
            afterAlif++;
          }
          emit('ا', i, afterAlif);
          i = afterAlif;
          isWordStart = false;
          continue;
        }
      }

      // 3. الألف المقصورة مع ألف خنجرية (ىٰ): داخل الكلمة تصبح (ا) مثل (هَدَىٰنِي -> هداني)، وفي آخرها (ي) مثل (مُوسَىٰ -> موسي)
      if (cp == 0x0649 && hasDaggerAlif) {
        emit(hasMoreLetters ? 'ا' : 'ي', i, clusterEnd);
        i = clusterEnd;
        isWordStart = false;
        continue;
      }

      // 4. الهمزة (ء) في الرسم العثماني:
      if (cp == 0x0621) {
        // (ءٰ) مثل (قُرۡءَٰنًا -> قرانا)
        if (hasDaggerAlif) {
          emit('ا', i, clusterEnd);
          i = clusterEnd;
          isWordStart = false;
          continue;
        }
        // (ءا) مثل (ءَامَنُوا -> امنوا، ٱلۡءَاخِرَةِ -> الاخره)
        if (clusterEnd < end && _isAlifVariant(input.codeUnitAt(clusterEnd))) {
          int nextClusterEnd = clusterEnd + 1;
          while (nextClusterEnd < end &&
              (_isIgnorableMark(input.codeUnitAt(nextClusterEnd)) ||
                  input.codeUnitAt(nextClusterEnd) == 0x06E6)) {
            nextClusterEnd++;
          }
          emit('ا', i, nextClusterEnd);
          i = nextClusterEnd;
          isWordStart = false;
          continue;
        }
        // همزة متوسطة مكسورة أو بعد ياء (إِسۡرَٰٓءِيلَ -> اسراييل، خَطِيٓءَتُهُۥ -> خطييته)
        if (hasMoreLetters) {
          if (hasKasra || (buf.isNotEmpty && buf.toString().endsWith('ي'))) {
            emit('ي', i, clusterEnd);
            i = clusterEnd;
            isWordStart = false;
            continue;
          }
          // همزة متوسطة مضمومة (يَءُودُهُۥ -> يووده، رَءُوفٌ -> رووف)
          if (hasDamma) {
            emit('و', i, clusterEnd);
            i = clusterEnd;
            isWordStart = false;
            continue;
          }
        }
      }

      final mapped = _mapBaseChar(cp);
      if (mapped != null) {
        emit(mapped, i, clusterEnd);
        if (hasDaggerAlif) {
          emit('ا', i, clusterEnd);
        }
        isWordStart = false;
      }
      i = clusterEnd;
    }

    return _MappedNormalizedText(
      text: buf.toString(),
      origStarts: starts,
      origEnds: ends,
    );
  }

  static bool _isWhitespace(int cp) =>
      cp == 0x20 || cp == 0x09 || cp == 0x0A || cp == 0x0D;

  static bool _isIgnorableMark(int cp) {
    return (cp >= 0x0610 && cp <= 0x061A) ||
        (cp >= 0x064B && cp <= 0x065F) ||
        cp == 0x0640 ||
        (cp >= 0x06D6 && cp <= 0x06E4) ||
        (cp >= 0x06E9 && cp <= 0x06ED);
  }

  static bool _isAlifVariant(int cp) {
    return cp == 0x0627 ||
        cp == 0x0623 ||
        cp == 0x0625 ||
        cp == 0x0622 ||
        cp == 0x0671;
  }

  static bool _isArabicLetter(int cp) {
    return (cp >= 0x0621 && cp <= 0x063A) ||
        (cp >= 0x0641 && cp <= 0x064A) ||
        cp == 0x0671 ||
        cp == 0x06E7 ||
        cp == 0x06E8;
  }

  static bool _hasFollowingArabicLetter(String input, int from, int end) {
    for (int j = from; j < end; j++) {
      if (_isArabicLetter(input.codeUnitAt(j))) return true;
    }
    return false;
  }

  static String? _mapBaseChar(int cp) {
    if (_isAlifVariant(cp)) return 'ا';
    switch (cp) {
      case 0x0629: // ة
        return 'ه';
      case 0x0649: // ى
      case 0x0626: // ئ
      case 0x06E7: // ۧ ياء صغيرة عالية (إِبۡرَٰهِـۧمَ)
        return 'ي';
      case 0x0624: // ؤ
        return 'و';
      case 0x06E8: // ۨ نون صغيرة عالية (نُۨجِي)
        return 'ن';
      default:
        // الإبقاء على الأحرف العربية والأرقام والحروف اللاتينية فقط
        if ((cp >= 0x0621 && cp <= 0x063A) ||
            (cp >= 0x0641 && cp <= 0x064A) ||
            (cp >= 0x0660 && cp <= 0x0669) ||
            (cp >= 0x30 && cp <= 0x39) ||
            (cp >= 0x41 && cp <= 0x5A) ||
            (cp >= 0x61 && cp <= 0x7A)) {
          return String.fromCharCode(cp).toLowerCase();
        }
        return null;
    }
  }
}
