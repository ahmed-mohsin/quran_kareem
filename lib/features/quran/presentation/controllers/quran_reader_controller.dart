import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/storage/user_settings_storage.dart';
import '../../data/sample_mushaf_pages.dart';
import '../../data/surah_index_data.dart';

/// متحكم مشترك لحالة القراءة في المصحف الشريف، العلامات المرجعية، الحفظ، والربط مع فهرس السور
class QuranReaderController extends ChangeNotifier {
  QuranReaderController({
    int? initialPage,
    Set<String>? initialBookmarks,
    Set<String>? initialSavedForHifz,
    bool persist = true,
  }) : _currentPage = (initialPage ?? UserSettingsStorage.instance.lastPage)
           .clamp(1, SampleMushafRepository.totalMushafPages),
       _persist = persist {
    _bookmarkedAyahs.addAll(
      initialBookmarks ?? UserSettingsStorage.instance.bookmarkedAyahs,
    );
    _savedForHifzAyahs.addAll(
      initialSavedForHifz ?? UserSettingsStorage.instance.savedForHifzAyahs,
    );
  }

  final bool _persist;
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
    if (_persist) {
      unawaited(
        UserSettingsStorage.instance.setBookmarkedAyahs(_bookmarkedAyahs),
      );
    }
    return added;
  }

  bool toggleSavedForHifz(int surahNumber, int ayahNumber) {
    final key = ayahKey(surahNumber, ayahNumber);
    final added = _savedForHifzAyahs.add(key);
    if (!added) {
      _savedForHifzAyahs.remove(key);
    }
    notifyListeners();
    if (_persist) {
      unawaited(
        UserSettingsStorage.instance.setSavedForHifzAyahs(_savedForHifzAyahs),
      );
    }
    return added;
  }

  void goToPage(int pageNumber) {
    final target = pageNumber.clamp(1, SampleMushafRepository.totalMushafPages);
    if (_currentPage == target) return;
    _currentPage = target;
    notifyListeners();
    if (_persist) {
      unawaited(UserSettingsStorage.instance.setLastPage(_currentPage));
    }
  }

  void goToSurah(SurahMetadata surah) {
    goToPage(surah.startPage);
  }

  void goToJuz(JuzMetadata juz) {
    goToPage(juz.startPage);
  }
}
