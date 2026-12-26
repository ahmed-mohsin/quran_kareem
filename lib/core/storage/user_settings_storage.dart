import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../responsive/screen_type.dart';
import '../theme/app_theme_mode.dart';
import '../theme/quran_font_family.dart';

/// خدمة التخزين المحلي الدائم لإعدادات المستخدم وحالة القراءة عبر جميع المنصات
class UserSettingsStorage {
  UserSettingsStorage._();

  static final UserSettingsStorage instance = UserSettingsStorage._();

  static const String _keyThemeMode = 'user_theme_mode';
  static const String _keyFontScale = 'user_font_scale';
  static const String _keyQuranFont = 'user_quran_font';
  static const String _keySpreadPreference = 'user_spread_preference';
  static const String _keyLastPage = 'user_last_page';
  static const String _keyBookmarkedAyahs = 'user_bookmarked_ayahs';
  static const String _keySavedHifzAyahs = 'user_saved_hifz_ayahs';
  static const String _keyTafsirSource = 'user_tafsir_source';
  static const String _keyHijriDayOffset = 'user_hijri_day_offset';
  static const String _keySilentInitialTafsirsDone =
      'silent_initial_tafsirs_done';
  static const String _keyUserDeletedTafsirs = 'user_deleted_tafsirs';
  static const String _keyShowReaderBottomBar = 'user_show_reader_bottom_bar';
  static const String _keyAudioReciterId = 'user_audio_reciter_id';
  static const String _keyAudioPlaybackSpeed = 'user_audio_playback_speed';
  static const String _keyAudioAutoFlipPage = 'user_audio_auto_flip_page';
  static const String _keyAudioPlaylistJson = 'user_audio_playlist_json';
  static const String _keyAudioPlaylistLoop = 'user_audio_playlist_loop';
  static const String _keyTafsirFollowAudio = 'user_tafsir_follow_audio';
  static const String _keyRecentQuranSearches = 'user_recent_quran_searches';

  static const int _maxRecentQuranSearches = 10;

  static const double _minFontScale = 0.72;
  static const double _maxFontScale = 1.90;
  static const int _totalMushafPages = 604;

  SharedPreferences? _prefs;

  final ValueNotifier<int> hijriDayOffsetNotifier = ValueNotifier<int>(0);

  AppThemeMode _themeMode = AppThemeMode.day;
  double _fontScale = 1.0;
  QuranFontFamily _quranFont = QuranFontFamily.meQuran;
  SpreadPreference _spreadPreference = SpreadPreference.auto;
  int _lastPage = 1;
  Set<String> _bookmarkedAyahs = <String>{};
  Set<String> _savedForHifzAyahs = <String>{};
  String? _tafsirSourceName;
  bool _silentInitialTafsirsDone = false;
  Set<String> _userDeletedTafsirs = <String>{};
  bool _showReaderBottomBar = true;
  String _audioReciterId = 'minshawi_mujawwad';
  double _audioPlaybackSpeed = 1.0;
  bool _audioAutoFlipPage = true;
  String? _audioPlaylistJson;
  bool _audioPlaylistLoop = false;
  bool _tafsirFollowAudio = false;
  List<String> _recentQuranSearches = <String>[];

  AppThemeMode get themeMode => _themeMode;
  double get fontScale => _fontScale;
  QuranFontFamily get quranFont => _quranFont;
  SpreadPreference get spreadPreference => _spreadPreference;
  int get lastPage => _lastPage;
  Set<String> get bookmarkedAyahs => Set<String>.from(_bookmarkedAyahs);
  Set<String> get savedForHifzAyahs => Set<String>.from(_savedForHifzAyahs);
  String? get tafsirSourceName => _tafsirSourceName;
  int get hijriDayOffset => hijriDayOffsetNotifier.value;
  bool get silentInitialTafsirsDone => _silentInitialTafsirsDone;
  Set<String> get userDeletedTafsirs => Set<String>.from(_userDeletedTafsirs);
  bool get showReaderBottomBar => _showReaderBottomBar;
  String get audioReciterId => _audioReciterId;
  double get audioPlaybackSpeed => _audioPlaybackSpeed;
  bool get audioAutoFlipPage => _audioAutoFlipPage;
  String? get audioPlaylistJson => _audioPlaylistJson;
  bool get audioPlaylistLoop => _audioPlaylistLoop;
  bool get tafsirFollowAudio => _tafsirFollowAudio;
  List<String> get recentQuranSearches =>
      List<String>.unmodifiable(_recentQuranSearches);

  /// تهيئة التخزين وقراءة القيم المحفوظة قبل تشغيل التطبيق لمنع أي وميض عند البدء
  Future<void> init({SharedPreferences? prefs}) async {
    try {
      _prefs = prefs ?? await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
      return;
    }

    final storage = _prefs;
    if (storage == null) return;

    final savedTheme = storage.getString(_keyThemeMode);
    _themeMode = _enumByName(AppThemeMode.values, savedTheme, AppThemeMode.day);

    final savedScale = storage.getDouble(_keyFontScale);
    _fontScale = (savedScale ?? 1.0).clamp(_minFontScale, _maxFontScale);

    final savedFont = storage.getString(_keyQuranFont);
    _quranFont = _enumByName(
      QuranFontFamily.values,
      savedFont,
      QuranFontFamily.meQuran,
    );

    final savedSpread = storage.getString(_keySpreadPreference);
    _spreadPreference = _enumByName(
      SpreadPreference.values,
      savedSpread,
      SpreadPreference.auto,
    );

    final savedPage = storage.getInt(_keyLastPage);
    _lastPage = (savedPage ?? 1).clamp(1, _totalMushafPages);

    _bookmarkedAyahs = Set<String>.from(
      storage.getStringList(_keyBookmarkedAyahs) ?? const <String>[],
    );
    _savedForHifzAyahs = Set<String>.from(
      storage.getStringList(_keySavedHifzAyahs) ?? const <String>[],
    );

    _tafsirSourceName = storage.getString(_keyTafsirSource);
    hijriDayOffsetNotifier.value = (storage.getInt(_keyHijriDayOffset) ?? 0)
        .clamp(-2, 2);
    _silentInitialTafsirsDone =
        storage.getBool(_keySilentInitialTafsirsDone) ?? false;
    _userDeletedTafsirs = Set<String>.from(
      storage.getStringList(_keyUserDeletedTafsirs) ?? const <String>[],
    );
    _showReaderBottomBar = storage.getBool(_keyShowReaderBottomBar) ?? true;
    _audioReciterId =
        storage.getString(_keyAudioReciterId) ?? 'minshawi_mujawwad';
    _audioPlaybackSpeed = (storage.getDouble(_keyAudioPlaybackSpeed) ?? 1.0)
        .clamp(0.5, 2.0);
    _audioAutoFlipPage = storage.getBool(_keyAudioAutoFlipPage) ?? true;
    _audioPlaylistJson = storage.getString(_keyAudioPlaylistJson);
    _audioPlaylistLoop = storage.getBool(_keyAudioPlaylistLoop) ?? false;
    _tafsirFollowAudio = storage.getBool(_keyTafsirFollowAudio) ?? false;
    _recentQuranSearches = List<String>.from(
      storage.getStringList(_keyRecentQuranSearches) ?? const <String>[],
    );
  }

  Future<SharedPreferences?> _ensurePrefs() async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      return null;
    }
  }

  static T _enumByName<T extends Enum>(
    List<T> values,
    String? name,
    T fallback,
  ) {
    if (name == null || name.isEmpty) return fallback;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return fallback;
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    _themeMode = mode;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setString(_keyThemeMode, mode.name);
    } catch (_) {}
  }

  Future<void> setFontScale(double scale) async {
    final clamped = scale.clamp(_minFontScale, _maxFontScale);
    _fontScale = clamped;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setDouble(_keyFontScale, clamped);
    } catch (_) {}
  }

  Future<void> setQuranFont(QuranFontFamily font) async {
    _quranFont = font;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setString(_keyQuranFont, font.name);
    } catch (_) {}
  }

  Future<void> setSpreadPreference(SpreadPreference preference) async {
    _spreadPreference = preference;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setString(_keySpreadPreference, preference.name);
    } catch (_) {}
  }

  Future<void> setLastPage(int page) async {
    final clamped = page.clamp(1, _totalMushafPages);
    _lastPage = clamped;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setInt(_keyLastPage, clamped);
    } catch (_) {}
  }

  Future<void> setBookmarkedAyahs(Set<String> keys) async {
    _bookmarkedAyahs = Set<String>.from(keys);
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setStringList(
        _keyBookmarkedAyahs,
        _bookmarkedAyahs.toList(growable: false),
      );
    } catch (_) {}
  }

  Future<void> setSavedForHifzAyahs(Set<String> keys) async {
    _savedForHifzAyahs = Set<String>.from(keys);
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setStringList(
        _keySavedHifzAyahs,
        _savedForHifzAyahs.toList(growable: false),
      );
    } catch (_) {}
  }

  Future<void> setTafsirSourceName(String? sourceName) async {
    _tafsirSourceName = sourceName;
    try {
      final prefs = await _ensurePrefs();
      if (sourceName == null) {
        await prefs?.remove(_keyTafsirSource);
      } else {
        await prefs?.setString(_keyTafsirSource, sourceName);
      }
    } catch (_) {}
  }

  Future<void> setHijriDayOffset(int offset) async {
    final clamped = offset.clamp(-2, 2);
    hijriDayOffsetNotifier.value = clamped;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setInt(_keyHijriDayOffset, clamped);
    } catch (_) {}
  }

  Future<void> setSilentInitialTafsirsDone(bool done) async {
    _silentInitialTafsirsDone = done;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setBool(_keySilentInitialTafsirsDone, done);
    } catch (_) {}
  }

  Future<void> markTafsirUserDeleted(String sourceName) async {
    _userDeletedTafsirs.add(sourceName);
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setStringList(
        _keyUserDeletedTafsirs,
        _userDeletedTafsirs.toList(growable: false),
      );
    } catch (_) {}
  }

  Future<void> clearTafsirUserDeleted(String sourceName) async {
    if (!_userDeletedTafsirs.remove(sourceName)) return;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setStringList(
        _keyUserDeletedTafsirs,
        _userDeletedTafsirs.toList(growable: false),
      );
    } catch (_) {}
  }

  Future<void> setShowReaderBottomBar(bool show) async {
    _showReaderBottomBar = show;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setBool(_keyShowReaderBottomBar, show);
    } catch (_) {}
  }

  Future<void> setAudioReciterId(String reciterId) async {
    _audioReciterId = reciterId;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setString(_keyAudioReciterId, reciterId);
    } catch (_) {}
  }

  Future<void> setAudioPlaybackSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.0);
    _audioPlaybackSpeed = clamped;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setDouble(_keyAudioPlaybackSpeed, clamped);
    } catch (_) {}
  }

  Future<void> setAudioAutoFlipPage(bool enabled) async {
    _audioAutoFlipPage = enabled;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setBool(_keyAudioAutoFlipPage, enabled);
    } catch (_) {}
  }

  Future<void> setAudioPlaylistJson(String? json) async {
    final normalized = (json == null || json.isEmpty) ? null : json;
    _audioPlaylistJson = normalized;
    try {
      final prefs = await _ensurePrefs();
      if (normalized == null) {
        await prefs?.remove(_keyAudioPlaylistJson);
      } else {
        await prefs?.setString(_keyAudioPlaylistJson, normalized);
      }
    } catch (_) {}
  }

  Future<void> setAudioPlaylistLoop(bool loop) async {
    _audioPlaylistLoop = loop;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setBool(_keyAudioPlaylistLoop, loop);
    } catch (_) {}
  }

  Future<void> setTafsirFollowAudio(bool follow) async {
    _tafsirFollowAudio = follow;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setBool(_keyTafsirFollowAudio, follow);
    } catch (_) {}
  }

  Future<void> addRecentQuranSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _recentQuranSearches.remove(trimmed);
    _recentQuranSearches.insert(0, trimmed);
    if (_recentQuranSearches.length > _maxRecentQuranSearches) {
      _recentQuranSearches = _recentQuranSearches.sublist(
        0,
        _maxRecentQuranSearches,
      );
    }
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setStringList(
        _keyRecentQuranSearches,
        List<String>.from(_recentQuranSearches),
      );
    } catch (_) {}
  }

  Future<void> removeRecentQuranSearch(String query) async {
    if (!_recentQuranSearches.remove(query)) return;
    try {
      final prefs = await _ensurePrefs();
      await prefs?.setStringList(
        _keyRecentQuranSearches,
        List<String>.from(_recentQuranSearches),
      );
    } catch (_) {}
  }

  Future<void> clearRecentQuranSearches() async {
    if (_recentQuranSearches.isEmpty) return;
    _recentQuranSearches = <String>[];
    try {
      final prefs = await _ensurePrefs();
      await prefs?.remove(_keyRecentQuranSearches);
    } catch (_) {}
  }

  /// إعادة ضبط الحالة المؤقتة في الاختبارات وقراءة القيم الوهمية الجديدة
  @visibleForTesting
  Future<void> resetForTesting() async {
    _prefs = null;
    _themeMode = AppThemeMode.day;
    _fontScale = 1.0;
    _quranFont = QuranFontFamily.meQuran;
    _spreadPreference = SpreadPreference.auto;
    _lastPage = 1;
    _bookmarkedAyahs = <String>{};
    _savedForHifzAyahs = <String>{};
    _tafsirSourceName = null;
    hijriDayOffsetNotifier.value = 0;
    _silentInitialTafsirsDone = false;
    _userDeletedTafsirs = <String>{};
    _showReaderBottomBar = true;
    _audioReciterId = 'minshawi_mujawwad';
    _audioPlaybackSpeed = 1.0;
    _audioAutoFlipPage = true;
    _audioPlaylistJson = null;
    _audioPlaylistLoop = false;
    _tafsirFollowAudio = false;
    _recentQuranSearches = <String>[];
    await init();
  }
}
