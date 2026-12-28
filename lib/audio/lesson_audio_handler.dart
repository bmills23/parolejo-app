import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'asset_cache.dart';
import 'lesson_audio_controller.dart';
import 'resume_point.dart';

abstract class LessonAudioEngine {
  Stream<PlaybackEvent> get playbackEventStream;
  bool get playing;
  ProcessingState get processingState;
  Duration get position;
  Duration get bufferedPosition;
  double get speed;
  Stream<Duration> get positionStream;
  Stream<Duration> get wordPositionStream;
  Stream<Duration?> get durationStream;
  Stream<bool> get playingStream;
  Stream<double> get speedStream;
  Stream<LoopMode> get loopModeStream;

  Future<void> setAsset(String assetPath);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> setLoopMode(LoopMode mode);
  Future<void> stop();
}

class JustAudioLessonAudioEngine implements LessonAudioEngine {
  final AudioPlayer _player;
  final AssetLoader _loader;

  JustAudioLessonAudioEngine({AudioPlayer? player, AssetLoader? loader})
    : _player = player ?? AudioPlayer(),
      _loader = loader ?? AssetLoader();

  @override
  Stream<PlaybackEvent> get playbackEventStream => _player.playbackEventStream;

  @override
  bool get playing => _player.playing;

  @override
  ProcessingState get processingState => _player.processingState;

  @override
  Duration get position => _player.position;

  @override
  Duration get bufferedPosition => _player.bufferedPosition;

  @override
  double get speed => _player.speed;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  // One shared stream for the player's lifetime: each createPositionStream
  // call starts a timer that is only released with the player.
  @override
  late final Stream<Duration> wordPositionStream = _player.createPositionStream(
    minPeriod: const Duration(milliseconds: 40),
    maxPeriod: const Duration(milliseconds: 40),
  );

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<double> get speedStream => _player.speedStream;

  @override
  Stream<LoopMode> get loopModeStream => _player.loopModeStream;

  @override
  Future<void> setAsset(String assetPath) =>
      _loader.run(assetPath, () => _player.setAsset(assetPath));

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  @override
  Future<void> stop() => _player.stop();
}

/// Background-capable audio handler: wraps a just_audio player and broadcasts
/// state to the system notification / lock screen via audio_service.
class LessonAudioHandler extends BaseAudioHandler
    with SeekHandler
    implements LessonAudioController {
  final LessonAudioEngine _player;
  int? _loadedLesson;
  int _loads = 0;

  /// Whether the lesson played to its end and has not been moved since.
  bool _finished = false;
  ProcessingState? _lastState;

  /// Told where to resume a lesson whenever that changes for good: on any
  /// pause (the lock screen, a headset and a phone call included), when
  /// another lesson takes over, and now and then while playing, because the
  /// system may end the app without warning.
  final void Function(int lesson, int seconds)? onPosition;

  LessonAudioHandler({LessonAudioEngine? player, this.onPosition})
    : _player = player ?? JustAudioLessonAudioEngine() {
    // Mirror just_audio's state into audio_service's PlaybackState so the
    // notification / lock-screen controls stay in sync.
    // Not with pipe(): it would keep stop() from adding a state of its own.
    _player.playbackEventStream.map(_toPlaybackState).listen(playbackState.add);
    _player.playbackEventStream.listen((_) => _watchForEnd());
    _player.durationStream.listen((d) => _duration = d ?? Duration.zero);
    _player.playingStream.listen((playing) {
      _saveTimer?.cancel();
      _saveTimer = null;
      if (playing) {
        _saveTimer = Timer.periodic(_saveEvery, (_) => _savePosition());
      } else {
        _savePosition();
      }
    });
  }

  static const _saveEvery = Duration(seconds: 10);
  Timer? _saveTimer;
  Duration _duration = Duration.zero;

  void _savePosition() {
    final lesson = _loadedLesson;
    if (lesson == null) return;
    onPosition?.call(
      lesson,
      _finished ? 0 : resumeSeconds(_player.position, _duration),
    );
  }

  /// just_audio stays "playing" at the end of a recording, and play() there
  /// is silent. Pause instead, so the next play() can start the lesson over.
  /// Only the change to completed counts: a seek repeats the old state first.
  void _watchForEnd() {
    final state = _player.processingState;
    if (state == _lastState) return;
    _lastState = state;
    if (state != ProcessingState.completed) return;
    _finished = true;
    // Not from inside the event: just_audio delivers these synchronously.
    scheduleMicrotask(() {
      if (_finished) _player.pause();
    });
  }

  PlaybackState _toPlaybackState(PlaybackEvent event) {
    final playing = _player.playing;
    return PlaybackState(
      controls: [
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.stop,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0],
      processingState: switch (_player.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
    );
  }

  @override
  int? get loadedLesson => _loadedLesson;

  @override
  Duration get position => _player.position;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<double> get speedStream => _player.speedStream;

  @override
  Stream<Duration> get wordPositionStream => _player.wordPositionStream;

  @override
  Stream<bool> get loopStream =>
      _player.loopModeStream.map((m) => m != LoopMode.off);

  @override
  Future<void> loadLesson(int index, String title) async {
    if (_loadedLesson == index) return;
    final wasPlaying = _player.playing;
    if (wasPlaying) _savePosition();
    final load = ++_loads;
    // From here the player holds neither lesson until the load succeeds.
    _loadedLesson = null;
    _finished = false;
    final nn = index.toString().padLeft(2, '0');
    mediaItem.add(
      MediaItem(
        id: 'lesson-$nn',
        title: title,
        album: 'Esperanto in 12 Lessons',
      ),
    );
    // just_audio keeps "playing" across a change of source, so without this
    // the new lesson would start by itself.
    if (wasPlaying) {
      await _player.pause();
      if (load != _loads) return; // overtaken by a newer request
    }
    // AAC/M4A: iOS (AVFoundation) cannot decode the upstream OGG files.
    try {
      await _player.setAsset('assets/audio/$nn.m4a');
    } on Object {
      if (load != _loads) return; // interrupted by a newer request
      rethrow;
    }
    if (load == _loads) _loadedLesson = index;
  }

  @override
  void forgetLesson() {
    _loads++; // a load under way no longer counts either
    _loadedLesson = null;
  }

  @override
  Future<void> play() async {
    if (_finished) await seek(Duration.zero);
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) {
    _finished = false;
    return _player.seek(position);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> setLoop(bool loop) =>
      _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);

  @override
  Future<void> stop() async {
    // just_audio's stop() falls back to the position of its last event, which
    // can be well behind; pause() reports the real one, to be saved.
    await _player.pause();
    await _player.stop();
    await super.stop();
  }
}
