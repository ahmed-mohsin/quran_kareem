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
  String? _highlightedAyahKey;
  int? _preferredPlaySurahNumber;
  int? _preferredPlayAyahNumber;
  final Set<String> _bookmarkedAyahs = <String>{};
  final Set<String> _savedForHifzAyahs = <String>{};

  int get currentPage => _currentPage;

  /// مفتاح الآية المبرزة مؤقتاً بعد الانتقال إليها من نتائج البحث (رقم السورة:رقم الآية)
  String? get highlightedAyahKey => _highlightedAyahKey;

  /// السورة/الآية التي فتحها المستخدم تحديداً على الصفحة الحالية (مثل اختيار سورة تبدأ منتصف الصفحة من الفهرس)
  int? get preferredPlaySurahNumber => _preferredPlaySurahNumber;
  int? get preferredPlayAyahNumber => _preferredPlayAyahNumber;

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

  void goToPage(int pageNumber, {bool clearHighlight = true}) {
    final target = pageNumber.clamp(1, SampleMushafRepository.totalMushafPages);
    final highlightChanged = clearHighlight && _highlightedAyahKey != null;
    final preferredChanged =
        _preferredPlaySurahNumber != null || _preferredPlayAyahNumber != null;
    if (_currentPage == target && !highlightChanged && !preferredChanged) {
      return;
    }
    _currentPage = target;
    _preferredPlaySurahNumber = null;
    _preferredPlayAyahNumber = null;
    if (clearHighlight) {
      _highlightedAyahKey = null;
    }
    notifyListeners();
    if (_persist) {
      unawaited(UserSettingsStorage.instance.setLastPage(_currentPage));
    }
  }

  /// الانتقال المباشر إلى آية محددة من نتائج البحث مع إبرازها داخل صفحة المصحف
  void goToAyah({
    required int pageNumber,
    required int surahNumber,
    required int ayahNumber,
  }) {
    final target = pageNumber.clamp(1, SampleMushafRepository.totalMushafPages);
    final key = ayahKey(surahNumber, ayahNumber);
    final pageChanged = _currentPage != target;
    _currentPage = target;
    _highlightedAyahKey = key;
    _preferredPlaySurahNumber = surahNumber;
    _preferredPlayAyahNumber = ayahNumber;
    notifyListeners();
    if (_persist && pageChanged) {
      unawaited(UserSettingsStorage.instance.setLastPage(_currentPage));
    }
  }

  void clearHighlightedAyah() {
    if (_highlightedAyahKey == null) return;
    _highlightedAyahKey = null;
    notifyListeners();
  }

  void goToSurah(SurahMetadata surah) {
    final target = surah.startPage.clamp(
      1,
      SampleMushafRepository.totalMushafPages,
    );
    final pageChanged = _currentPage != target;
    _currentPage = target;
    _highlightedAyahKey = null;
    _preferredPlaySurahNumber = surah.number;
    _preferredPlayAyahNumber = 1;
    notifyListeners();
    if (_persist && pageChanged) {
      unawaited(UserSettingsStorage.instance.setLastPage(_currentPage));
    }
  }

  void goToJuz(JuzMetadata juz) {
    goToPage(juz.startPage);
  }
}
