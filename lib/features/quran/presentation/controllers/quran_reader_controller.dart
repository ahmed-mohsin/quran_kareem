import 'package:flutter/foundation.dart';

import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';

/// متحكم مشترك لحالة القراءة في المصحف الشريف، العلامات المرجعية، الحفظ، والربط مع فهرس السور
class QuranReaderController extends ChangeNotifier {
  QuranReaderController({int initialPage = 1})
    : _currentPage = initialPage.clamp(
        1,
        SampleMushafRepository.totalMushafPages,
      );

  int _currentPage;
  final Set<String> _bookmarkedAyahs = <String>{};
  final Set<String> _savedForHifzAyahs = <String>{};

  int get currentPage => _currentPage;

  SurahMetadata get currentSurah => SurahIndexData.surahForPage(_currentPage);

  int get currentJuz => SurahIndexData.juzForPage(_currentPage);

  Set<String> get bookmarkedAyahKeys => Set.unmodifiable(_bookmarkedAyahs);

  Set<String> get savedAyahKeys => Set.unmodifiable(_savedForHifzAyahs);

  /// مفتاح فريد عالمياً لكل آية (رقم السورة:رقم الآية)
  static String ayahKey(int surahNumber, int ayahNumber) =>
      '$surahNumber:$ayahNumber';

  bool isBookmarked(int surahNumber, int ayahNumber) =>
      _bookmarkedAyahs.contains(ayahKey(surahNumber, ayahNumber));

  bool isSavedForHifz(int surahNumber, int ayahNumber) =>
      _savedForHifzAyahs.contains(ayahKey(surahNumber, ayahNumber));

  bool toggleBookmark(int surahNumber, int ayahNumber) {
    final key = ayahKey(surahNumber, ayahNumber);
    final added = _bookmarkedAyahs.add(key);
    if (!added) {
      _bookmarkedAyahs.remove(key);
    }
    notifyListeners();
    return added;
  }

  bool toggleSavedForHifz(int surahNumber, int ayahNumber) {
    final key = ayahKey(surahNumber, ayahNumber);
    final added = _savedForHifzAyahs.add(key);
    if (!added) {
      _savedForHifzAyahs.remove(key);
    }
    notifyListeners();
    return added;
  }

  void goToPage(int pageNumber) {
    final target = pageNumber.clamp(1, SampleMushafRepository.totalMushafPages);
    if (_currentPage == target) return;
    _currentPage = target;
    notifyListeners();
  }

  void goToSurah(SurahMetadata surah) {
    goToPage(surah.startPage);
  }

  void goToJuz(JuzMetadata juz) {
    goToPage(juz.startPage);
  }
}
