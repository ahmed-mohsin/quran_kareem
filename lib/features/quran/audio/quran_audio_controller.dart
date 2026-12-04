import 'dart:async';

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

  AyahSearchResult? _currentAyah;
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

  SleepTimerState _sleepTimer = const SleepTimerState.off();
  Timer? _sleepTimerTicker;
  Timer? _pauseGapTimer;

  int _playToken = 0;
  int? _completedTokenHandled;

  QuranReciter get reciter => _reciter;
  double get playbackSpeed => _playbackSpeed;
  bool get autoFlipPage => _autoFlipPage;

  AyahSearchResult? get currentAyah => _currentAyah;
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

  SleepTimerState get sleepTimer => _sleepTimer;

  void syncFromStorage() {
    final storage = UserSettingsStorage.instance;
    _reciter = QuranReciters.byId(storage.audioReciterId);
    _playbackSpeed = storage.audioPlaybackSpeed;
    _autoFlipPage = storage.audioAutoFlipPage;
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

  Future<void> playAyah({
    required int surahNumber,
    required int ayahNumber,
    bool resetRepeatCounters = true,
  }) async {
    if (!QuranRepository.instance.isLoaded) {
      await QuranRepository.instance.ensureLoaded();
    }
    final target = QuranRepository.instance.getAyah(surahNumber, ayahNumber);
    if (target == null) return;

    if (resetRepeatCounters) {
      _currentAyahIteration = 1;
      _currentRangeIteration = 1;
    }

    await _loadAndPlayTarget(target);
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
      await _loadAndPlayTarget(_currentAyah!);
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
    _isPlaying = false;
    _isLoading = false;
    _isPausedBetweenAyahs = false;
    _errorMessage = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;
    notifyListeners();
    await _engine.stop();
  }

  Future<void> nextAyah() async {
    final current = _currentAyah;
    if (current == null) return;
    _currentAyahIteration = 1;

    final next = _resolveNextAyah(current, ignoreRepeatLoop: false);
    if (next == null) {
      await stop();
      return;
    }
    await _loadAndPlayTarget(next);
  }

  Future<void> previousAyah() async {
    final current = _currentAyah;
    if (current == null) return;
    _currentAyahIteration = 1;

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
    await _loadAndPlayTarget(prev);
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
    if (current != null) {
      final shouldResume = _isPlaying || _isPausedBetweenAyahs;
      await _loadAndPlayTarget(current, autoPlay: shouldResume);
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
  }) async {
    _cancelPauseGapTimer();
    final token = ++_playToken;
    _completedTokenHandled = null;
    _currentAyah = target;
    _isPausedBetweenAyahs = false;
    _errorMessage = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _isLoading = true;
    _isPlaying = autoPlay;
    notifyListeners();

    await _ensureEngineInitialized();
    if (token != _playToken) return;

    final url = _reciter.ayahUrl(target.surahNumber, target.ayah.number);
    final localPath = await AudioOfflineManager.instance.getLocalFilePath(
      _reciter.id,
      target.surahNumber,
      target.ayah.number,
    );
    if (token != _playToken) return;

    try {
      await _engine.setSource(
        url: url,
        localFilePath: localPath,
        metadata: QuranAudioMediaMetadata.forAyah(
          reciter: _reciter,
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
      if (localPath == null) {
        unawaited(
          AudioOfflineManager.instance.cacheAyahInBackground(
            _reciter,
            target.surahNumber,
            target.ayah.number,
          ),
        );
      }
      final upcoming = _resolveNextAyah(target, ignoreRepeatLoop: true);
      if (upcoming != null) {
        unawaited(
          AudioOfflineManager.instance.cacheAyahInBackground(
            _reciter,
            upcoming.surahNumber,
            upcoming.ayah.number,
          ),
        );
      }
    } catch (_) {
      if (token != _playToken) return;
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
      _scheduleNextLoad(() => _loadAndPlayTarget(current));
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
      _scheduleNextLoad(() => _loadAndPlayTarget(rawNext));
      return;
    }

    // نطاق الصفحة الحالية / السورة الحالية / المدى المخصص
    final nextInScope = _nextWithinBoundedScope(current, rawNext);
    if (nextInScope != null) {
      _scheduleNextLoad(() => _loadAndPlayTarget(nextInScope));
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
        _scheduleNextLoad(() => _loadAndPlayTarget(loopStart));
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
    _sleepTimer = const SleepTimerState.off();
    _completedTokenHandled = null;
    syncFromStorage();
    notifyListeners();
  }
}
