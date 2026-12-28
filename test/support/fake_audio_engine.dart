import 'dart:async';

import 'package:esperanto12/audio/lesson_audio_handler.dart';
import 'package:just_audio/just_audio.dart';

/// Behaves like just_audio where it matters: `playing` stays true when a
/// recording ends, play() at the end is silent, a newer load interrupts an
/// older one, and stop() falls back to the position of the last event.
class FakeAudioEngine implements LessonAudioEngine {
  // Synchronous, as in just_audio: a listener must not call back into the
  // player while an event is being delivered.
  final _events = StreamController<PlaybackEvent>.broadcast(sync: true);
  final _playing = StreamController<bool>.broadcast();
  final _positions = StreamController<Duration>.broadcast();
  final _durations = StreamController<Duration?>.broadcast();
  final calls = <String>[];

  /// Assets whose load fails.
  final broken = <String>{};

  /// Holds each load open until completed.
  Completer<void>? loading;
  String? source;
  int _loads = 0;
  Duration _eventPosition = Duration.zero;

  void reach(ProcessingState state, Duration at) {
    processingState = state;
    position = _eventPosition = at;
    _events.add(PlaybackEvent());
  }

  /// Playback getting to [at], which just_audio shows without an event.
  void playTo(Duration at) => _positions.add(position = at);

  void reportDuration(Duration d) => _durations.add(d);

  void _setPlaying(bool value) {
    if (playing == value) return;
    playing = value;
    _eventPosition = position;
    _playing.add(value);
    _events.add(PlaybackEvent());
  }

  /// A phone call or another app taking the audio.
  void interrupt() => _setPlaying(false);

  @override
  bool playing = false;
  @override
  Duration position = Duration.zero;
  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  double get speed => 1;
  @override
  Stream<PlaybackEvent> get playbackEventStream => _events.stream;
  @override
  Stream<Duration> get positionStream => _positions.stream;
  @override
  Stream<Duration> get wordPositionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => _durations.stream;
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<double> get speedStream => const Stream.empty();
  @override
  Stream<LoopMode> get loopModeStream => const Stream.empty();

  @override
  Future<void> setAsset(String assetPath) async {
    final load = ++_loads;
    calls.add('load ${assetPath.split('/').last}');
    source = assetPath;
    await loading?.future;
    if (load != _loads) throw PlayerInterruptedException('interrupted');
    if (broken.contains(assetPath)) throw StateError('cannot decode');
    reach(ProcessingState.ready, Duration.zero);
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _setPlaying(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _setPlaying(false);
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek ${position.inSeconds}');
    // just_audio first repeats the old state with the new position.
    reach(processingState, position);
    reach(ProcessingState.ready, position);
  }

  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> setLoopMode(LoopMode mode) async {}

  @override
  Future<void> stop() async {
    calls.add('stop');
    processingState = ProcessingState.idle;
    if (playing) position = _eventPosition;
    _setPlaying(false);
  }
}
