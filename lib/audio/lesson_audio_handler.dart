import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'lesson_audio_controller.dart';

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

  JustAudioLessonAudioEngine([AudioPlayer? player])
    : _player = player ?? AudioPlayer();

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
  Future<void> setAsset(String assetPath) async {
    await _player.setAsset(assetPath);
  }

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

  LessonAudioHandler({LessonAudioEngine? player})
    : _player = player ?? JustAudioLessonAudioEngine() {
    // Mirror just_audio's state into audio_service's PlaybackState so the
    // notification / lock-screen controls stay in sync.
    _player.playbackEventStream.map(_toPlaybackState).pipe(playbackState);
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
    final nn = index.toString().padLeft(2, '0');
    mediaItem.add(
      MediaItem(
        id: 'lesson-$nn',
        title: title,
        album: 'Esperanto in 12 Lessons',
      ),
    );
    // AAC/M4A: iOS (AVFoundation) cannot decode the upstream OGG files.
    await _player.setAsset('assets/audio/$nn.m4a');
    _loadedLesson = index;
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> setLoop(bool loop) =>
      _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }
}
