import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'quran_audio_models.dart';

/// حالة محرك التشغيل الصوتي الموحدة
enum EnginePlaybackState { idle, loading, buffering, ready, completed }

/// ردود الفعل القادمة من إشعار النظام، شاشة القفل، أو سماعات الرأس
@immutable
class AudioEngineCallbacks {
  const AudioEngineCallbacks({
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onNext,
    required this.onPrevious,
    required this.onSeek,
  });

  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function() onStop;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrevious;
  final Future<void> Function(Duration position) onSeek;
}

/// واجهة محرك التشغيل الصوتي المجردة (تفصل `just_audio` عن منطق التطبيق وتسهل الاختبارات)
abstract class QuranAudioEngine {
  Stream<EnginePlaybackState> get stateStream;
  Stream<bool> get playingStream;
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;

  Future<void> init(AudioEngineCallbacks callbacks);

  Future<void> setSource({
    required String url,
    String? localFilePath,
    required QuranAudioMediaMetadata metadata,
  });

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

/// معالج التشغيل في الخلفية وإشعار النظام / شاشة القفل عبر `audio_service`
class _QuranBackgroundAudioHandler extends BaseAudioHandler with SeekHandler {
  AudioEngineCallbacks? callbacks;

  void updateMetadata(QuranAudioMediaMetadata meta) {
    mediaItem.add(
      MediaItem(
        id: meta.id,
        title: meta.title,
        artist: meta.artist,
        album: meta.album,
        duration: meta.duration,
      ),
    );
  }

  void updateMediaDuration(Duration? duration) {
    final current = mediaItem.value;
    if (current == null || duration == null) return;
    if (current.duration == duration) return;
    mediaItem.add(current.copyWith(duration: duration));
  }

  void updatePlayback({
    required bool playing,
    required EnginePlaybackState engineState,
    required Duration position,
    required double speed,
  }) {
    final processingState = switch (engineState) {
      EnginePlaybackState.idle => AudioProcessingState.idle,
      EnginePlaybackState.loading => AudioProcessingState.loading,
      EnginePlaybackState.buffering => AudioProcessingState.buffering,
      EnginePlaybackState.ready => AudioProcessingState.ready,
      EnginePlaybackState.completed => AudioProcessingState.completed,
    };

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: processingState,
        playing: playing,
        updatePosition: position,
        speed: speed,
      ),
    );
  }

  @override
  Future<void> play() async => await callbacks?.onPlay();

  @override
  Future<void> pause() async => await callbacks?.onPause();

  @override
  Future<void> stop() async {
    await callbacks?.onStop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async => await callbacks?.onNext();

  @override
  Future<void> skipToPrevious() async => await callbacks?.onPrevious();

  @override
  Future<void> seek(Duration position) async =>
      await callbacks?.onSeek(position);
}

/// المحرك الإنتاجي المبني على `just_audio` + `audio_service` + `audio_session`
class JustAudioServiceEngine implements QuranAudioEngine {
  static _QuranBackgroundAudioHandler? _sharedHandler;
  static bool _audioServiceInitAttempted = false;

  AudioPlayer? _player;
  AudioEngineCallbacks? _callbacks;
  bool _initialized = false;
  bool _resumeAfterInterruption = false;
  double _currentSpeed = 1.0;

  final StreamController<EnginePlaybackState> _stateController =
      StreamController<EnginePlaybackState>.broadcast();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _durationController =
      StreamController<Duration?>.broadcast();

  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  @override
  Stream<EnginePlaybackState> get stateStream => _stateController.stream;

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  Future<AudioPlayer> _ensurePlayer() async {
    if (_player != null) return _player!;
    final player = AudioPlayer();
    _player = player;

    _subscriptions.add(
      player.playerStateStream.listen((playerState) {
        final mapped = switch (playerState.processingState) {
          ProcessingState.idle => EnginePlaybackState.idle,
          ProcessingState.loading => EnginePlaybackState.loading,
          ProcessingState.buffering => EnginePlaybackState.buffering,
          ProcessingState.ready => EnginePlaybackState.ready,
          ProcessingState.completed => EnginePlaybackState.completed,
        };
        if (!_stateController.isClosed) _stateController.add(mapped);
        if (!_playingController.isClosed) {
          _playingController.add(playerState.playing);
        }
        _sharedHandler?.updatePlayback(
          playing: playerState.playing,
          engineState: mapped,
          position: player.position,
          speed: _currentSpeed,
        );
      }),
    );

    _subscriptions.add(
      player.positionStream.listen((pos) {
        if (!_positionController.isClosed) _positionController.add(pos);
      }),
    );

    _subscriptions.add(
      player.durationStream.listen((dur) {
        if (!_durationController.isClosed) _durationController.add(dur);
        _sharedHandler?.updateMediaDuration(dur);
      }),
    );

    return player;
  }

  @override
  Future<void> init(AudioEngineCallbacks callbacks) async {
    _callbacks = callbacks;
    if (_initialized) {
      _sharedHandler?.callbacks = callbacks;
      return;
    }
    _initialized = true;

    await _ensurePlayer();

    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _subscriptions.add(
        session.becomingNoisyEventStream.listen((_) {
          unawaited(_callbacks?.onPause() ?? Future<void>.value());
        }),
      );
      _subscriptions.add(
        session.interruptionEventStream.listen((event) {
          final player = _player;
          if (player == null) return;
          if (event.begin) {
            if (player.playing) {
              _resumeAfterInterruption = true;
              unawaited(_callbacks?.onPause() ?? Future<void>.value());
            }
          } else {
            if (event.type != AudioInterruptionType.pause &&
                _resumeAfterInterruption) {
              _resumeAfterInterruption = false;
              unawaited(_callbacks?.onPlay() ?? Future<void>.value());
            } else {
              _resumeAfterInterruption = false;
            }
          }
        }),
      );
    } catch (_) {
      // بعض المنصات أو بيئات التشغيل لا توفر AudioSession الكامل
    }

    if (!_audioServiceInitAttempted) {
      _audioServiceInitAttempted = true;
      try {
        _sharedHandler = await AudioService.init<_QuranBackgroundAudioHandler>(
          builder: () => _QuranBackgroundAudioHandler()..callbacks = callbacks,
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'com.itcorner.quran_kareem.audio',
            androidNotificationChannelName: 'تلاوة القرآن الكريم',
            androidNotificationOngoing: true,
            androidStopForegroundOnPause: true,
          ),
        );
      } catch (_) {
        // نستمر بالمشغل الأساسي حتى لو تعذر تسجيل خدمة الخلفية على هذه المنصة
      }
    } else {
      _sharedHandler?.callbacks = callbacks;
    }
  }

  @override
  Future<void> setSource({
    required String url,
    String? localFilePath,
    required QuranAudioMediaMetadata metadata,
  }) async {
    final player = await _ensurePlayer();
    _sharedHandler?.updateMetadata(metadata);

    if (localFilePath != null && !kIsWeb && localFilePath.startsWith('/')) {
      try {
        await player.setFilePath(localFilePath);
      } catch (_) {
        await player.setUrl(url);
      }
    } else {
      await player.setUrl(url);
    }

    if (_currentSpeed != 1.0) {
      await player.setSpeed(_currentSpeed);
    }
  }

  @override
  Future<void> play() async {
    final player = await _ensurePlayer();
    try {
      final session = await AudioSession.instance;
      await session.setActive(true);
    } catch (_) {}
    await player.play();
  }

  @override
  Future<void> pause() async {
    _resumeAfterInterruption = false;
    await _player?.pause();
  }

  @override
  Future<void> stop() async {
    _resumeAfterInterruption = false;
    await _player?.stop();
    _sharedHandler?.updatePlayback(
      playing: false,
      engineState: EnginePlaybackState.idle,
      position: Duration.zero,
      speed: _currentSpeed,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    await _player?.seek(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    _currentSpeed = speed.clamp(0.5, 2.0);
    await _player?.setSpeed(_currentSpeed);
  }

  @override
  Future<void> dispose() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _player?.dispose();
    _player = null;
    await _stateController.close();
    await _playingController.close();
    await _positionController.close();
    await _durationController.close();
  }
}

/// محرك صوتي وهمي للاختبارات (Unit & Widget Tests) دون الحاجة لمكونات أصلية أو شبكة
class FakeQuranAudioEngine implements QuranAudioEngine {
  final StreamController<EnginePlaybackState> _stateController =
      StreamController<EnginePlaybackState>.broadcast();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _durationController =
      StreamController<Duration?>.broadcast();

  final List<String> loadedUrls = <String>[];
  final List<String?> loadedLocalPaths = <String?>[];
  final List<QuranAudioMediaMetadata> loadedMetadata =
      <QuranAudioMediaMetadata>[];

  AudioEngineCallbacks? callbacks;
  EnginePlaybackState currentState = EnginePlaybackState.idle;
  bool isPlaying = false;
  double currentSpeed = 1.0;
  Duration currentPosition = Duration.zero;
  Duration currentDuration = const Duration(seconds: 6);
  Object? errorOnSetSource;

  @override
  Stream<EnginePlaybackState> get stateStream => _stateController.stream;

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  @override
  Future<void> init(AudioEngineCallbacks callbacks) async {
    this.callbacks = callbacks;
  }

  @override
  Future<void> setSource({
    required String url,
    String? localFilePath,
    required QuranAudioMediaMetadata metadata,
  }) async {
    if (errorOnSetSource != null) {
      throw errorOnSetSource!;
    }
    loadedUrls.add(url);
    loadedLocalPaths.add(localFilePath);
    loadedMetadata.add(metadata);
    currentState = EnginePlaybackState.ready;
    currentPosition = Duration.zero;
    _stateController.add(currentState);
    _durationController.add(currentDuration);
    _positionController.add(currentPosition);
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    currentState = EnginePlaybackState.ready;
    _stateController.add(currentState);
    _playingController.add(true);
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    _playingController.add(false);
  }

  @override
  Future<void> stop() async {
    isPlaying = false;
    currentState = EnginePlaybackState.idle;
    currentPosition = Duration.zero;
    _playingController.add(false);
    _stateController.add(currentState);
    _positionController.add(Duration.zero);
  }

  @override
  Future<void> seek(Duration position) async {
    currentPosition = position;
    _positionController.add(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    currentSpeed = speed;
  }

  void simulatePosition(Duration position) {
    currentPosition = position;
    _positionController.add(position);
  }

  void simulateCompleted() {
    isPlaying = false;
    currentState = EnginePlaybackState.completed;
    _playingController.add(false);
    _stateController.add(EnginePlaybackState.completed);
  }

  @override
  Future<void> dispose() async {
    await _stateController.close();
    await _playingController.close();
    await _positionController.close();
    await _durationController.close();
  }
}
