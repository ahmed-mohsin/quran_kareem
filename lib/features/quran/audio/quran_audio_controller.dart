import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/storage/user_settings_storage.dart';
import '../data/quran_repository.dart';
import '../data/surah_index_data.dart';
import 'audio_offline_manager.dart';
import 'quran_audio_engine.dart';
import 'quran_audio_models.dart';
import 'quran_reciter.dart';

/// المتحكم المركزي في التلاوة الصوتية، الحفظ بالتكرار، مؤقت الإيقاف، وتقليب الصفحات التلقائي
class QuranAudioController extends ChangeNotifier {
  QuranAudioController._({QuranAudioEngine? engine})
    : _engine = engine ?? JustAudioServiceEngine() {
    syncFromStorage();
  }

  static final QuranAudioController instance = QuranAudioController._();

  QuranAudioEngine _engine;
  bool _engineInitialized = false;
  final List<StreamSubscription<dynamic>> _engineSubs =
      <StreamSubscription<dynamic>>[];

  QuranReciter _reciter = QuranReciters.defaultReciter;
  double _playbackSpeed = 1.0;
  bool _autoFlipPage = true;

  /// جميع سور القرآن تبدأ بالبسملة ما عدا الفاتحة (البسملة هي الآية ١) وسورة التوبة (رقم ٩)
  static bool surahRequiresBasmalah(int surahNumber) =>
      surahNumber > 1 && surahNumber != 9;

  AyahSearchResult? _currentAyah;
  bool _isPlayingBasmalah = false;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isPausedBetweenAyahs = false;
  String? _errorMessage;
  String? _statusNotice;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  HifzRepeatConfig _repeatConfig = const HifzRepeatConfig.off();
  int _currentAyahIteration = 1;
  int _currentRangeIteration = 1;

  final List<QuranPlaylistItem> _playlist = <QuranPlaylistItem>[];
  int? _activePlaylistIndex;
  int _currentPlaylistItemIteration = 1;
  bool _loopPlaylist = false;
  int _playlistIdSeq = 0;

  SleepTimerState _sleepTimer = const SleepTimerState.off();
  Timer? _sleepTimerTicker;
  Timer? _pauseGapTimer;

  int _playToken = 0;
  int? _completedTokenHandled;

  QuranReciter get reciter => _reciter;
  double get playbackSpeed => _playbackSpeed;
  bool get autoFlipPage => _autoFlipPage;

  AyahSearchResult? get currentAyah => _currentAyah;
  bool get isPlayingBasmalah => _isPlayingBasmalah;
  int? get playingBasmalahSurahNumber =>
      _isPlayingBasmalah ? _currentAyah?.surahNumber : null;
  String? get activeAyahKey => _currentAyah == null
      ? null
      : '${_currentAyah!.surahNumber}:${_currentAyah!.ayah.number}';
  bool get hasActiveSession => _currentAyah != null;

  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get isPausedBetweenAyahs => _isPausedBetweenAyahs;
  bool get isActivelyPlaying => _isPlaying || _isPausedBetweenAyahs;
  String? get errorMessage => _errorMessage;
  String? get statusNotice => _statusNotice;
  Duration get position => _position;
  Duration get duration => _duration;

  HifzRepeatConfig get repeatConfig => _repeatConfig;
  int get currentAyahIteration => _currentAyahIteration;
  int get currentRangeIteration => _currentRangeIteration;

  List<QuranPlaylistItem> get playlist =>
      List<QuranPlaylistItem>.unmodifiable(_playlist);
  int? get activePlaylistIndex => _activePlaylistIndex;
  bool get isPlaylistMode =>
      _activePlaylistIndex != null &&
      _activePlaylistIndex! >= 0 &&
      _activePlaylistIndex! < _playlist.length;
  QuranPlaylistItem? get activePlaylistItem =>
      isPlaylistMode ? _playlist[_activePlaylistIndex!] : null;
  int get currentPlaylistItemIteration => _currentPlaylistItemIteration;
  bool get loopPlaylist => _loopPlaylist;

  QuranReciter get activeReciter {
    final overrideId = activePlaylistItem?.reciterId;
    if (overrideId != null && overrideId.isNotEmpty) {
      return QuranReciters.byId(overrideId);
    }
    return _reciter;
  }

  QuranReciter reciterForPlaylistItem(QuranPlaylistItem item) {
    final overrideId = item.reciterId;
    if (overrideId != null && overrideId.isNotEmpty) {
      return QuranReciters.byId(overrideId);
    }
    return _reciter;
  }

  SleepTimerState get sleepTimer => _sleepTimer;

  void syncFromStorage() {
    final storage = UserSettingsStorage.instance;
    _reciter = QuranReciters.byId(storage.audioReciterId);
    _playbackSpeed = storage.audioPlaybackSpeed;
    _autoFlipPage = storage.audioAutoFlipPage;
    _loopPlaylist = storage.audioPlaylistLoop;
    _playlist.clear();
    final rawPlaylist = storage.audioPlaylistJson;
    if (rawPlaylist != null && rawPlaylist.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPlaylist);
        if (decoded is List) {
          for (final entry in decoded) {
            if (entry is Map) {
              final item = QuranPlaylistItem.fromJson(
                Map<String, dynamic>.from(entry),
              );
              if (item != null) {
                _playlist.add(item);
              }
            }
          }
        }
      } catch (_) {}
    }
  }

  void _persistPlaylist() {
    if (_playlist.isEmpty) {
      unawaited(UserSettingsStorage.instance.setAudioPlaylistJson(null));
      return;
    }
    final encoded = jsonEncode(
      _playlist.map((item) => item.toJson()).toList(growable: false),
    );
    unawaited(UserSettingsStorage.instance.setAudioPlaylistJson(encoded));
  }

  String _nextPlaylistId() =>
      'pl_${DateTime.now().microsecondsSinceEpoch}_${++_playlistIdSeq}';

  void addSurahToPlaylist(
    int surahNumber, {
    int repeatCount = 1,
    String? reciterId,
    bool seedCurrentIfActive = true,
  }) {
    if (surahNumber < 1 || surahNumber > 114) return;
    final clampedRepeat = repeatCount.clamp(1, 99);
    final normalizedReciterId =
        (reciterId == null || reciterId.trim().isEmpty)
        ? null
        : reciterId.trim();
    final newItem = QuranPlaylistItem(
      id: _nextPlaylistId(),
      surahNumber: surahNumber,
      repeatCount: clampedRepeat,
      reciterId: normalizedReciterId,
    );

    if (seedCurrentIfActive && _currentAyah != null && !isPlaylistMode) {
      final currentItem = QuranPlaylistItem(
        id: _nextPlaylistId(),
        surahNumber: _currentAyah!.surahNumber,
        repeatCount: 1,
        reciterId: null,
      );
      _playlist.insert(0, currentItem);
      _playlist.insert(1, newItem);
      _activePlaylistIndex = 0;
      _currentPlaylistItemIteration = 1;
    } else {
      _playlist.add(newItem);
    }

    _persistPlaylist();
    notifyListeners();
  }

  Future<void> playPlaylist({int startIndex = 0}) async {
    if (_playlist.isEmpty) return;
    if (!QuranRepository.instance.isLoaded) {
      await QuranRepository.instance.ensureLoaded();
    }
    final idx = startIndex.clamp(0, _playlist.length - 1);
    final item = _playlist[idx];
    final target = QuranRepository.instance.getAyah(item.surahNumber, 1);
    if (target == null) return;

    _activePlaylistIndex = idx;
    _currentPlaylistItemIteration = 1;
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;

    await _loadAndPlayTarget(
      target,
      playBasmalah: _shouldPlayBasmalahBefore(target, allowBasmalah: true),
    );
  }

  Future<void> playPlaylistItemAt(int index) => playPlaylist(startIndex: index);

  Future<void> nextPlaylistItem() async {
    if (!isPlaylistMode) return;
    final nextIdx = _activePlaylistIndex! + 1;
    if (nextIdx < _playlist.length) {
      await playPlaylist(startIndex: nextIdx);
    } else if (_loopPlaylist && _playlist.isNotEmpty) {
      await playPlaylist(startIndex: 0);
    }
  }

  Future<void> previousPlaylistItem() async {
    if (!isPlaylistMode) return;
    final prevIdx = _activePlaylistIndex! - 1;
    if (prevIdx >= 0) {
      await playPlaylist(startIndex: prevIdx);
    }
  }

  void updatePlaylistItemRepeatCount(int index, int repeatCount) {
    if (index < 0 || index >= _playlist.length) return;
    final clamped = repeatCount.clamp(1, 99);
    _playlist[index] = _playlist[index].copyWith(repeatCount: clamped);
    if (index == _activePlaylistIndex &&
        _currentPlaylistItemIteration > clamped) {
      _currentPlaylistItemIteration = clamped;
    }
    _persistPlaylist();
    notifyListeners();
  }

  Future<void> updatePlaylistItemReciter(int index, String? reciterId) async {
    if (index < 0 || index >= _playlist.length) return;
    final normalized = (reciterId == null || reciterId.trim().isEmpty)
        ? null
        : reciterId.trim();
    final item = _playlist[index];
    _playlist[index] = normalized == null
        ? item.copyWith(clearReciter: true)
        : item.copyWith(reciterId: normalized);
    final resolved = reciterForPlaylistItem(_playlist[index]);
    unawaited(AudioOfflineManager.instance.refreshReciterIndex(resolved.id));
    _persistPlaylist();
    notifyListeners();

    if (index == _activePlaylistIndex && _currentAyah != null) {
      final shouldResume = _isPlaying || _isPausedBetweenAyahs;
      await _loadAndPlayTarget(
        _currentAyah!,
        autoPlay: shouldResume,
        playBasmalah: _isPlayingBasmalah,
      );
    }
  }

  Future<void> removePlaylistItemAt(int index) async {
    if (index < 0 || index >= _playlist.length) return;
    _playlist.removeAt(index);

    if (_activePlaylistIndex != null) {
      if (index < _activePlaylistIndex!) {
        _activePlaylistIndex = _activePlaylistIndex! - 1;
      } else if (index == _activePlaylistIndex!) {
        if (_playlist.isEmpty) {
          _activePlaylistIndex = null;
          _currentPlaylistItemIteration = 1;
        } else {
          final nextIdx = index.clamp(0, _playlist.length - 1);
          _persistPlaylist();
          notifyListeners();
          if (_isPlaying || _isPausedBetweenAyahs) {
            await playPlaylist(startIndex: nextIdx);
            return;
          } else {
            _activePlaylistIndex = null;
            _currentPlaylistItemIteration = 1;
          }
        }
      }
    }

    _persistPlaylist();
    notifyListeners();
  }

  void reorderPlaylistItem(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _playlist.length) return;
    var targetIndex = newIndex;
    if (targetIndex > oldIndex) targetIndex--;
    if (targetIndex < 0 || targetIndex >= _playlist.length) return;
    if (targetIndex == oldIndex) return;

    final moved = _playlist.removeAt(oldIndex);
    _playlist.insert(targetIndex, moved);

    if (_activePlaylistIndex != null) {
      final active = _activePlaylistIndex!;
      if (active == oldIndex) {
        _activePlaylistIndex = targetIndex;
      } else if (oldIndex < active && targetIndex >= active) {
        _activePlaylistIndex = active - 1;
      } else if (oldIndex > active && targetIndex <= active) {
        _activePlaylistIndex = active + 1;
      }
    }

    _persistPlaylist();
    notifyListeners();
  }

  void setLoopPlaylist(bool enabled) {
    if (_loopPlaylist == enabled) return;
    _loopPlaylist = enabled;
    unawaited(UserSettingsStorage.instance.setAudioPlaylistLoop(enabled));
    notifyListeners();
  }

  void clearPlaylist() {
    if (_playlist.isEmpty && _activePlaylistIndex == null) return;
    _playlist.clear();
    _activePlaylistIndex = null;
    _currentPlaylistItemIteration = 1;
    _persistPlaylist();
    notifyListeners();
  }

  Future<void> _ensureEngineInitialized() async {
    if (_engineInitialized) return;
    _engineInitialized = true;

    await _engine.init(
      AudioEngineCallbacks(
        onPlay: resume,
        onPause: pause,
        onStop: stop,
        onNext: nextAyah,
        onPrevious: previousAyah,
        onSeek: seek,
      ),
    );

    _engineSubs.add(
      _engine.playingStream.listen((playing) {
        if (!_isPausedBetweenAyahs && _isPlaying != playing) {
          _isPlaying = playing;
          notifyListeners();
        }
      }),
    );

    _engineSubs.add(
      _engine.positionStream.listen((pos) {
        if (_position != pos) {
          _position = pos;
          notifyListeners();
        }
      }),
    );

    _engineSubs.add(
      _engine.durationStream.listen((dur) {
        final resolved = dur ?? Duration.zero;
        if (_duration != resolved) {
          _duration = resolved;
          notifyListeners();
        }
      }),
    );

    _engineSubs.add(
      _engine.stateStream.listen((state) {
        if (state == EnginePlaybackState.loading ||
            state == EnginePlaybackState.buffering) {
          if (!_isLoading) {
            _isLoading = true;
            notifyListeners();
          }
        } else if (state == EnginePlaybackState.ready ||
            state == EnginePlaybackState.idle) {
          if (_isLoading) {
            _isLoading = false;
            notifyListeners();
          }
        } else if (state == EnginePlaybackState.completed) {
          _isLoading = false;
          _handleTrackCompleted();
        }
      }),
    );
  }

  void clearStatusNotice() {
    if (_statusNotice == null) return;
    _statusNotice = null;
    notifyListeners();
  }

  bool _shouldPlayBasmalahBefore(
    AyahSearchResult target, {
    required bool allowBasmalah,
  }) {
    return allowBasmalah &&
        target.ayah.number == 1 &&
        surahRequiresBasmalah(target.surahNumber);
  }

  Future<void> playAyah({
    required int surahNumber,
    required int ayahNumber,
    bool resetRepeatCounters = true,
    bool includeBasmalah = true,
    bool exitPlaylist = true,
  }) async {
    if (!QuranRepository.instance.isLoaded) {
      await QuranRepository.instance.ensureLoaded();
    }
    final target = QuranRepository.instance.getAyah(surahNumber, ayahNumber);
    if (target == null) return;

    if (exitPlaylist) {
      _activePlaylistIndex = null;
      _currentPlaylistItemIteration = 1;
    }

    if (resetRepeatCounters) {
      _currentAyahIteration = 1;
      _currentRangeIteration = 1;
    }

    await _loadAndPlayTarget(
      target,
      playBasmalah: _shouldPlayBasmalahBefore(
        target,
        allowBasmalah: includeBasmalah,
      ),
    );
  }

  Future<void> playPage(int pageNumber) async {
    if (!QuranRepository.instance.isLoaded) {
      await QuranRepository.instance.ensureLoaded();
    }
    final page = QuranRepository.instance.getPage(pageNumber);
    if (page.sections.isEmpty || page.sections.first.verses.isEmpty) return;
    final firstSection = page.sections.first;
    final firstAyah = firstSection.verses.first;
    await playAyah(
      surahNumber: firstSection.surahNumber,
      ayahNumber: firstAyah.number,
    );
  }

  Future<void> playSurah(int surahNumber) async {
    await playAyah(surahNumber: surahNumber, ayahNumber: 1);
  }

  Future<void> togglePlayPause({int? fallbackPageNumber}) async {
    if (_currentAyah == null) {
      await playPage(
        fallbackPageNumber ?? UserSettingsStorage.instance.lastPage,
      );
      return;
    }
    if (_isPlaying || _isPausedBetweenAyahs) {
      await pause();
    } else {
      await resume();
    }
  }

  Future<void> pause() async {
    _cancelPauseGapTimer();
    _isPlaying = false;
    _isPausedBetweenAyahs = false;
    notifyListeners();
    await _engine.pause();
  }

  Future<void> resume() async {
    if (_currentAyah == null) return;
    if (_errorMessage != null) {
      await _loadAndPlayTarget(
        _currentAyah!,
        playBasmalah: _isPlayingBasmalah,
      );
      return;
    }
    _isPausedBetweenAyahs = false;
    _isPlaying = true;
    notifyListeners();
    await _engine.play();
  }

  Future<void> stop() async {
    _playToken++;
    _cancelPauseGapTimer();
    _cancelSleepTimerInternal();
    _currentAyah = null;
    _isPlayingBasmalah = false;
    _isPlaying = false;
    _isLoading = false;
    _isPausedBetweenAyahs = false;
    _errorMessage = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;
    _activePlaylistIndex = null;
    _currentPlaylistItemIteration = 1;
    notifyListeners();
    await _engine.stop();
  }

  Future<void> nextAyah() async {
    final current = _currentAyah;
    if (current == null) return;
    _currentAyahIteration = 1;

    if (_isPlayingBasmalah) {
      await _loadAndPlayTarget(current, playBasmalah: false);
      return;
    }

    if (isPlaylistMode) {
      final rawNext = QuranRepository.instance.getAdjacentAyah(
        surahNumber: current.surahNumber,
        ayahNumber: current.ayah.number,
        delta: 1,
      );
      if (rawNext != null && rawNext.surahNumber == current.surahNumber) {
        await _loadAndPlayTarget(rawNext, playBasmalah: false);
        return;
      }
      final item = activePlaylistItem!;
      if (_currentPlaylistItemIteration < item.repeatCount) {
        _currentPlaylistItemIteration++;
        final first = QuranRepository.instance.getAyah(item.surahNumber, 1);
        if (first != null) {
          await _loadAndPlayTarget(
            first,
            playBasmalah: _shouldPlayBasmalahBefore(first, allowBasmalah: true),
          );
          return;
        }
      }
      if (_activePlaylistIndex! + 1 < _playlist.length) {
        await playPlaylist(startIndex: _activePlaylistIndex! + 1);
        return;
      }
      if (_loopPlaylist && _playlist.isNotEmpty) {
        await playPlaylist(startIndex: 0);
        return;
      }
      await stop();
      return;
    }

    final next = _resolveNextAyah(current, ignoreRepeatLoop: false);
    if (next == null) {
      await stop();
      return;
    }
    await _loadAndPlayTarget(
      next,
      playBasmalah: _shouldPlayBasmalahBefore(next, allowBasmalah: true),
    );
  }

  Future<void> previousAyah() async {
    final current = _currentAyah;
    if (current == null) return;
    _currentAyahIteration = 1;

    if (isPlaylistMode) {
      if (current.ayah.number > 1) {
        final prev = QuranRepository.instance.getAdjacentAyah(
          surahNumber: current.surahNumber,
          ayahNumber: current.ayah.number,
          delta: -1,
        );
        if (prev != null) {
          await _loadAndPlayTarget(prev, playBasmalah: false);
        }
        return;
      }
      if (_activePlaylistIndex! > 0) {
        await playPlaylist(startIndex: _activePlaylistIndex! - 1);
      }
      return;
    }

    final prev = QuranRepository.instance.getAdjacentAyah(
      surahNumber: current.surahNumber,
      ayahNumber: current.ayah.number,
      delta: -1,
    );
    if (prev == null) return;

    if (_repeatConfig.scope == AudioRepeatScope.customRange &&
        _repeatConfig.rangeStart != null) {
      final prevRef = AyahRef(
        surahNumber: prev.surahNumber,
        ayahNumber: prev.ayah.number,
      );
      if (prevRef.compareTo(_repeatConfig.rangeStart!) < 0) {
        return;
      }
    }
    await _loadAndPlayTarget(prev, playBasmalah: false);
  }

  Future<void> seek(Duration position) async {
    _position = position;
    notifyListeners();
    await _engine.seek(position);
  }

  Future<void> setReciter(QuranReciter newReciter) async {
    if (_reciter.id == newReciter.id) return;
    _reciter = newReciter;
    unawaited(UserSettingsStorage.instance.setAudioReciterId(newReciter.id));
    unawaited(AudioOfflineManager.instance.refreshReciterIndex(newReciter.id));
    notifyListeners();

    final current = _currentAyah;
    final hasPerSurahOverride =
        isPlaylistMode && activePlaylistItem?.reciterId != null;
    if (current != null && !hasPerSurahOverride) {
      final shouldResume = _isPlaying || _isPausedBetweenAyahs;
      await _loadAndPlayTarget(
        current,
        autoPlay: shouldResume,
        playBasmalah: _isPlayingBasmalah,
      );
    }
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = double.parse(speed.clamp(0.5, 2.0).toStringAsFixed(2));
    _playbackSpeed = clamped;
    unawaited(UserSettingsStorage.instance.setAudioPlaybackSpeed(clamped));
    notifyListeners();
    await _engine.setSpeed(clamped);
  }

  Future<void> setAutoFlipPage(bool enabled) async {
    if (_autoFlipPage == enabled) return;
    _autoFlipPage = enabled;
    unawaited(UserSettingsStorage.instance.setAudioAutoFlipPage(enabled));
    notifyListeners();
  }

  Future<void> applyRepeatConfig(
    HifzRepeatConfig config, {
    bool startImmediately = false,
    int? currentPage,
  }) async {
    var normalized = config;
    if (normalized.scope == AudioRepeatScope.customRange) {
      final start = normalized.rangeStart;
      final end = normalized.rangeEnd;
      if (start == null || end == null) {
        normalized = normalized.copyWith(scope: AudioRepeatScope.off);
      } else if (start.compareTo(end) > 0) {
        normalized = normalized.copyWith(rangeStart: end, rangeEnd: start);
      }
    }

    _repeatConfig = normalized;
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;
    notifyListeners();

    if (!startImmediately) return;

    if (normalized.scope == AudioRepeatScope.customRange &&
        normalized.rangeStart != null) {
      await playAyah(
        surahNumber: normalized.rangeStart!.surahNumber,
        ayahNumber: normalized.rangeStart!.ayahNumber,
      );
    } else if (normalized.scope == AudioRepeatScope.currentPage &&
        currentPage != null) {
      await playPage(currentPage);
    } else if (normalized.scope == AudioRepeatScope.currentSurah &&
        currentPage != null) {
      final surah = SurahIndexData.surahForPage(currentPage);
      await playSurah(surah.number);
    } else if (_currentAyah == null && currentPage != null) {
      await playPage(currentPage);
    } else if (_currentAyah != null && !_isPlaying) {
      await resume();
    }
  }

  void setSleepTimerDuration(Duration duration) {
    if (duration <= Duration.zero) {
      cancelSleepTimer();
      return;
    }
    _cancelSleepTimerInternal();
    _sleepTimer = SleepTimerState(
      mode: SleepTimerMode.duration,
      remainingDuration: duration,
    );
    _sleepTimerTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final currentRem = _sleepTimer.remainingDuration;
      if (_sleepTimer.mode != SleepTimerMode.duration || currentRem == null) {
        _cancelSleepTimerInternal();
        return;
      }
      final nextRem = currentRem - const Duration(seconds: 1);
      if (nextRem <= Duration.zero) {
        _triggerSleepTimerStop('توقفت التلاوة بانتهاء مؤقت الإيقاف');
      } else {
        _sleepTimer = SleepTimerState(
          mode: SleepTimerMode.duration,
          remainingDuration: nextRem,
        );
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void setSleepTimerAfterCurrentPage() {
    _cancelSleepTimerInternal();
    _sleepTimer = const SleepTimerState(mode: SleepTimerMode.afterCurrentPage);
    notifyListeners();
  }

  void setSleepTimerAfterCurrentSurah() {
    _cancelSleepTimerInternal();
    _sleepTimer = const SleepTimerState(mode: SleepTimerMode.afterCurrentSurah);
    notifyListeners();
  }

  void setSleepTimerAfterRepeats(int count) {
    final safeCount = count.clamp(1, 999);
    _cancelSleepTimerInternal();
    _sleepTimer = SleepTimerState(
      mode: SleepTimerMode.afterRepeats,
      remainingRepeats: safeCount,
    );
    notifyListeners();
  }

  void cancelSleepTimer() {
    if (!_sleepTimer.isActive) return;
    _cancelSleepTimerInternal();
    notifyListeners();
  }

  void _cancelSleepTimerInternal() {
    _sleepTimerTicker?.cancel();
    _sleepTimerTicker = null;
    _sleepTimer = const SleepTimerState.off();
  }

  void _cancelPauseGapTimer() {
    _pauseGapTimer?.cancel();
    _pauseGapTimer = null;
  }

  Future<void> _loadAndPlayTarget(
    AyahSearchResult target, {
    bool autoPlay = true,
    bool playBasmalah = false,
  }) async {
    _cancelPauseGapTimer();
    final token = ++_playToken;
    _completedTokenHandled = null;
    _currentAyah = target;
    _isPlayingBasmalah = playBasmalah;
    _isPausedBetweenAyahs = false;
    _errorMessage = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _isLoading = true;
    _isPlaying = autoPlay;
    notifyListeners();

    await _ensureEngineInitialized();
    if (token != _playToken) return;

    final effectiveReciter = activeReciter;
    final url = playBasmalah
        ? effectiveReciter.basmalahUrl
        : effectiveReciter.ayahUrl(target.surahNumber, target.ayah.number);
    final localPath = playBasmalah
        ? await AudioOfflineManager.instance.getLocalFilePath(
            effectiveReciter.id,
            1,
            1,
          )
        : await AudioOfflineManager.instance.getLocalFilePath(
            effectiveReciter.id,
            target.surahNumber,
            target.ayah.number,
          );
    if (token != _playToken) return;

    try {
      await _engine.setSource(
        url: url,
        localFilePath: localPath,
        metadata: playBasmalah
            ? QuranAudioMediaMetadata.forBasmalah(
                reciter: effectiveReciter,
                surahNumber: target.surahNumber,
                surahName: target.surahName,
              )
            : QuranAudioMediaMetadata.forAyah(
                reciter: effectiveReciter,
                surahNumber: target.surahNumber,
                surahName: target.surahName,
                ayahNumber: target.ayah.number,
              ),
      );
      if (token != _playToken) return;
      await _engine.setSpeed(_playbackSpeed);
      if (token != _playToken) return;
      _isLoading = false;
      if (autoPlay) {
        _isPlaying = true;
        notifyListeners();
        await _engine.play();
      } else {
        _isPlaying = false;
        notifyListeners();
      }

      // تخزين الآية الحالية أو التالية في الخلفية لتسريع التكرار والاستماع أوفلاين
      if (playBasmalah) {
        if (localPath == null) {
          unawaited(
            AudioOfflineManager.instance.cacheAyahInBackground(
              effectiveReciter,
              1,
              1,
            ),
          );
        }
        unawaited(
          AudioOfflineManager.instance.cacheAyahInBackground(
            effectiveReciter,
            target.surahNumber,
            target.ayah.number,
          ),
        );
      } else {
        if (localPath == null) {
          unawaited(
            AudioOfflineManager.instance.cacheAyahInBackground(
              effectiveReciter,
              target.surahNumber,
              target.ayah.number,
            ),
          );
        }
        final rawNext = QuranRepository.instance.getAdjacentAyah(
          surahNumber: target.surahNumber,
          ayahNumber: target.ayah.number,
          delta: 1,
        );
        if (isPlaylistMode &&
            (rawNext == null || rawNext.surahNumber != target.surahNumber)) {
          final item = activePlaylistItem!;
          int? nextSurahNumber;
          QuranReciter? nextReciter;
          if (_currentPlaylistItemIteration < item.repeatCount) {
            nextSurahNumber = item.surahNumber;
            nextReciter = effectiveReciter;
          } else if (_activePlaylistIndex! + 1 < _playlist.length) {
            final nextItem = _playlist[_activePlaylistIndex! + 1];
            nextSurahNumber = nextItem.surahNumber;
            nextReciter = reciterForPlaylistItem(nextItem);
          } else if (_loopPlaylist && _playlist.isNotEmpty) {
            final nextItem = _playlist.first;
            nextSurahNumber = nextItem.surahNumber;
            nextReciter = reciterForPlaylistItem(nextItem);
          }
          if (nextSurahNumber != null && nextReciter != null) {
            if (surahRequiresBasmalah(nextSurahNumber)) {
              unawaited(
                AudioOfflineManager.instance.cacheAyahInBackground(
                  nextReciter,
                  1,
                  1,
                ),
              );
            }
            unawaited(
              AudioOfflineManager.instance.cacheAyahInBackground(
                nextReciter,
                nextSurahNumber,
                1,
              ),
            );
          }
        } else {
          final upcoming = _resolveNextAyah(target, ignoreRepeatLoop: true);
          if (upcoming != null) {
            if (_shouldPlayBasmalahBefore(upcoming, allowBasmalah: true)) {
              unawaited(
                AudioOfflineManager.instance.cacheAyahInBackground(
                  effectiveReciter,
                  1,
                  1,
                ),
              );
            }
            unawaited(
              AudioOfflineManager.instance.cacheAyahInBackground(
                effectiveReciter,
                upcoming.surahNumber,
                upcoming.ayah.number,
              ),
            );
          }
        }
      }
    } catch (_) {
      if (token != _playToken) return;
      if (playBasmalah) {
        final fallbackLocalAyah = await AudioOfflineManager.instance
            .getLocalFilePath(
              effectiveReciter.id,
              target.surahNumber,
              target.ayah.number,
            );
        if (token != _playToken) return;
        if (fallbackLocalAyah != null) {
          await _loadAndPlayTarget(
            target,
            autoPlay: autoPlay,
            playBasmalah: false,
          );
          return;
        }
      }
      _isLoading = false;
      _isPlaying = false;
      _errorMessage =
          'تعذر تحميل تلاوة الآية، تأكد من الاتصال بالإنترنت أو حمّل السورة.';
      notifyListeners();
    }
  }

  void _handleTrackCompleted() {
    if (_completedTokenHandled == _playToken) return;
    _completedTokenHandled = _playToken;

    final current = _currentAyah;
    if (current == null) return;

    if (_isPlayingBasmalah) {
      unawaited(_loadAndPlayTarget(current, playBasmalah: false));
      return;
    }

    final isSingleOrOff =
        _repeatConfig.scope == AudioRepeatScope.off ||
        _repeatConfig.scope == AudioRepeatScope.singleAyah;

    // 1. تكرار الآية الواحدة إذا لم تكتمل مرات التكرار المطلوبة
    final repeatThisAyah =
        _repeatConfig.ayahRepeatCount == 0 ||
        _currentAyahIteration < _repeatConfig.ayahRepeatCount;

    if (isSingleOrOff && _consumeRepeatSleepIfNeeded()) {
      return;
    }

    if (repeatThisAyah) {
      _currentAyahIteration++;
      _scheduleNextLoad(() => _loadAndPlayTarget(current, playBasmalah: false));
      return;
    }

    // 2. الانتقال للآية التالية ضمن النطاق أو إيقاف عند الحدود
    _currentAyahIteration = 1;

    if (_repeatConfig.scope == AudioRepeatScope.singleAyah) {
      _finishPlaybackNormally();
      return;
    }

    final rawNext = QuranRepository.instance.getAdjacentAyah(
      surahNumber: current.surahNumber,
      ayahNumber: current.ayah.number,
      delta: 1,
    );

    if (isPlaylistMode) {
      if (rawNext != null && rawNext.surahNumber == current.surahNumber) {
        if (_sleepTimer.mode == SleepTimerMode.afterCurrentPage &&
            rawNext.pageNumber != current.pageNumber) {
          _triggerSleepTimerStop('توقفت التلاوة بنهاية الصفحة');
          return;
        }
        _scheduleNextLoad(() => _loadAndPlayTarget(rawNext, playBasmalah: false));
        return;
      }

      if (_sleepTimer.mode == SleepTimerMode.afterCurrentPage) {
        _triggerSleepTimerStop('توقفت التلاوة بنهاية الصفحة');
        return;
      }
      if (_sleepTimer.mode == SleepTimerMode.afterCurrentSurah) {
        _triggerSleepTimerStop('توقفت التلاوة بنهاية السورة');
        return;
      }

      final item = activePlaylistItem!;
      if (_currentPlaylistItemIteration < item.repeatCount) {
        _currentPlaylistItemIteration++;
        final firstAyah = QuranRepository.instance.getAyah(item.surahNumber, 1);
        if (firstAyah != null) {
          _scheduleNextLoad(
            () => _loadAndPlayTarget(
              firstAyah,
              playBasmalah: _shouldPlayBasmalahBefore(
                firstAyah,
                allowBasmalah: true,
              ),
            ),
          );
          return;
        }
      }

      if (_activePlaylistIndex! + 1 < _playlist.length) {
        _activePlaylistIndex = _activePlaylistIndex! + 1;
        _currentPlaylistItemIteration = 1;
        final nextItem = _playlist[_activePlaylistIndex!];
        final firstAyah = QuranRepository.instance.getAyah(
          nextItem.surahNumber,
          1,
        );
        if (firstAyah != null) {
          _scheduleNextLoad(
            () => _loadAndPlayTarget(
              firstAyah,
              playBasmalah: _shouldPlayBasmalahBefore(
                firstAyah,
                allowBasmalah: true,
              ),
            ),
          );
          return;
        }
      }

      if (_loopPlaylist && _playlist.isNotEmpty) {
        _activePlaylistIndex = 0;
        _currentPlaylistItemIteration = 1;
        final firstAyah = QuranRepository.instance.getAyah(
          _playlist.first.surahNumber,
          1,
        );
        if (firstAyah != null) {
          _scheduleNextLoad(
            () => _loadAndPlayTarget(
              firstAyah,
              playBasmalah: _shouldPlayBasmalahBefore(
                firstAyah,
                allowBasmalah: true,
              ),
            ),
          );
          return;
        }
      }

      _activePlaylistIndex = null;
      _currentPlaylistItemIteration = 1;
      _statusNotice = 'انتهت قائمة التشغيل';
      _finishPlaybackNormally();
      return;
    }

    if (_repeatConfig.scope == AudioRepeatScope.off) {
      if (rawNext == null) {
        _finishPlaybackNormally();
        return;
      }
      if (_sleepTimer.mode == SleepTimerMode.afterCurrentPage &&
          rawNext.pageNumber != current.pageNumber) {
        _triggerSleepTimerStop('توقفت التلاوة بنهاية الصفحة');
        return;
      }
      if (_sleepTimer.mode == SleepTimerMode.afterCurrentSurah &&
          rawNext.surahNumber != current.surahNumber) {
        _triggerSleepTimerStop('توقفت التلاوة بنهاية السورة');
        return;
      }
      _scheduleNextLoad(
        () => _loadAndPlayTarget(
          rawNext,
          playBasmalah: _shouldPlayBasmalahBefore(
            rawNext,
            allowBasmalah: true,
          ),
        ),
      );
      return;
    }

    // نطاق الصفحة الحالية / السورة الحالية / المدى المخصص
    final nextInScope = _nextWithinBoundedScope(current, rawNext);
    if (nextInScope != null) {
      _scheduleNextLoad(
        () => _loadAndPlayTarget(
          nextInScope,
          playBasmalah: _shouldPlayBasmalahBefore(
            nextInScope,
            allowBasmalah: true,
          ),
        ),
      );
      return;
    }

    // انتهت دورة كاملة من المقطع (صفحة / سورة / مدى مخصص)
    if (_sleepTimer.mode == SleepTimerMode.afterCurrentPage &&
        _repeatConfig.scope == AudioRepeatScope.currentPage) {
      _triggerSleepTimerStop('توقفت التلاوة بنهاية الصفحة');
      return;
    }
    if (_sleepTimer.mode == SleepTimerMode.afterCurrentSurah &&
        _repeatConfig.scope == AudioRepeatScope.currentSurah) {
      _triggerSleepTimerStop('توقفت التلاوة بنهاية السورة');
      return;
    }
    if (_consumeRepeatSleepIfNeeded()) {
      return;
    }

    final shouldRepeatRange =
        _repeatConfig.rangeRepeatCount == 0 ||
        _currentRangeIteration < _repeatConfig.rangeRepeatCount;

    if (shouldRepeatRange) {
      _currentRangeIteration++;
      final loopStart = _firstAyahOfCurrentScope(current);
      if (loopStart != null) {
        _scheduleNextLoad(
          () => _loadAndPlayTarget(
            loopStart,
            playBasmalah: _shouldPlayBasmalahBefore(
              loopStart,
              allowBasmalah: true,
            ),
          ),
        );
        return;
      }
    }

    _finishPlaybackNormally();
  }

  bool _consumeRepeatSleepIfNeeded() {
    if (_sleepTimer.mode != SleepTimerMode.afterRepeats) return false;
    final rem = (_sleepTimer.remainingRepeats ?? 1) - 1;
    if (rem <= 0) {
      _triggerSleepTimerStop('توقفت التلاوة بعد اكتمال العدد المحدد');
      return true;
    }
    _sleepTimer = SleepTimerState(
      mode: SleepTimerMode.afterRepeats,
      remainingRepeats: rem,
    );
    notifyListeners();
    return false;
  }

  AyahSearchResult? _resolveNextAyah(
    AyahSearchResult current, {
    required bool ignoreRepeatLoop,
  }) {
    final rawNext = QuranRepository.instance.getAdjacentAyah(
      surahNumber: current.surahNumber,
      ayahNumber: current.ayah.number,
      delta: 1,
    );
    if (_repeatConfig.scope == AudioRepeatScope.off ||
        _repeatConfig.scope == AudioRepeatScope.singleAyah) {
      return rawNext;
    }
    final inScope = _nextWithinBoundedScope(current, rawNext);
    if (inScope != null) return inScope;
    if (ignoreRepeatLoop) return null;
    return _firstAyahOfCurrentScope(current);
  }

  AyahSearchResult? _nextWithinBoundedScope(
    AyahSearchResult current,
    AyahSearchResult? rawNext,
  ) {
    if (rawNext == null) return null;
    switch (_repeatConfig.scope) {
      case AudioRepeatScope.currentPage:
        return rawNext.pageNumber == current.pageNumber ? rawNext : null;
      case AudioRepeatScope.currentSurah:
        return rawNext.surahNumber == current.surahNumber ? rawNext : null;
      case AudioRepeatScope.customRange:
        final end = _repeatConfig.rangeEnd;
        if (end == null) return null;
        final nextRef = AyahRef(
          surahNumber: rawNext.surahNumber,
          ayahNumber: rawNext.ayah.number,
        );
        return nextRef.compareTo(end) <= 0 ? rawNext : null;
      case AudioRepeatScope.off:
      case AudioRepeatScope.singleAyah:
        return rawNext;
    }
  }

  AyahSearchResult? _firstAyahOfCurrentScope(AyahSearchResult current) {
    switch (_repeatConfig.scope) {
      case AudioRepeatScope.currentPage:
        final page = QuranRepository.instance.getPage(current.pageNumber);
        if (page.sections.isEmpty || page.sections.first.verses.isEmpty) {
          return null;
        }
        final sec = page.sections.first;
        return AyahSearchResult(
          pageNumber: current.pageNumber,
          surahNumber: sec.surahNumber,
          surahName: sec.surahName,
          ayah: sec.verses.first,
        );
      case AudioRepeatScope.currentSurah:
        return QuranRepository.instance.getAyah(current.surahNumber, 1);
      case AudioRepeatScope.customRange:
        final start = _repeatConfig.rangeStart;
        if (start == null) return null;
        return QuranRepository.instance.getAyah(
          start.surahNumber,
          start.ayahNumber,
        );
      case AudioRepeatScope.off:
      case AudioRepeatScope.singleAyah:
        return current;
    }
  }

  void _scheduleNextLoad(Future<void> Function() action) {
    final gapSeconds = _repeatConfig.pauseBetweenAyahsSeconds;
    if (gapSeconds <= 0) {
      unawaited(action());
      return;
    }
    final token = _playToken;
    _cancelPauseGapTimer();
    _isPausedBetweenAyahs = true;
    _isPlaying = true;
    notifyListeners();
    _pauseGapTimer = Timer(Duration(seconds: gapSeconds), () {
      if (token != _playToken) return;
      _isPausedBetweenAyahs = false;
      unawaited(action());
    });
  }

  void _triggerSleepTimerStop(String notice) {
    _cancelPauseGapTimer();
    _cancelSleepTimerInternal();
    _isPlaying = false;
    _isLoading = false;
    _isPausedBetweenAyahs = false;
    _statusNotice = notice;
    notifyListeners();
    unawaited(_engine.pause());
  }

  void _finishPlaybackNormally() {
    _cancelPauseGapTimer();
    _isPlaying = false;
    _isLoading = false;
    _isPausedBetweenAyahs = false;
    _position = Duration.zero;
    notifyListeners();
    unawaited(_engine.pause());
  }

  @visibleForTesting
  Future<void> resetForTesting({QuranAudioEngine? engine}) async {
    _playToken++;
    _cancelPauseGapTimer();
    _cancelSleepTimerInternal();
    for (final sub in _engineSubs) {
      await sub.cancel();
    }
    _engineSubs.clear();
    if (_engineInitialized) {
      await _engine.dispose();
    }
    _engineInitialized = false;
    _engine = engine ?? FakeQuranAudioEngine();
    _currentAyah = null;
    _isPlayingBasmalah = false;
    _isPlaying = false;
    _isLoading = false;
    _isPausedBetweenAyahs = false;
    _errorMessage = null;
    _statusNotice = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _repeatConfig = const HifzRepeatConfig.off();
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;
    _playlist.clear();
    _activePlaylistIndex = null;
    _currentPlaylistItemIteration = 1;
    _loopPlaylist = false;
    _playlistIdSeq = 0;
    _sleepTimer = const SleepTimerState.off();
    _completedTokenHandled = null;
    syncFromStorage();
    notifyListeners();
  }
}
