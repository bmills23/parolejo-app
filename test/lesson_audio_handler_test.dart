import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:esperanto12/audio/lesson_audio_handler.dart';

class _FailThenSucceedEngine implements LessonAudioEngine {
  @override
  Stream<Duration> get wordPositionStream => const Stream.empty();

  final _events = StreamController<PlaybackEvent>.broadcast();
  final setAssetPaths = <String>[];

  @override
  Duration get bufferedPosition => Duration.zero;

  @override
  Stream<Duration?> get durationStream => const Stream.empty();

  @override
  bool playing = false;

  @override
  Stream<bool> get playingStream => const Stream.empty();

  @override
  Duration position = Duration.zero;

  @override
  Stream<Duration> get positionStream => const Stream.empty();

  @override
  ProcessingState processingState = ProcessingState.idle;

  @override
  Stream<PlaybackEvent> get playbackEventStream => _events.stream;

  final speeds = <double>[];
  final loops = <LoopMode>[];
  bool failFirstLoad = true;

  void emitEvent() => _events.add(PlaybackEvent());

  @override
  double speed = 1;

  @override
  Stream<double> get speedStream => const Stream.empty();

  @override
  Stream<LoopMode> get loopModeStream => const Stream.empty();

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setSpeed(double speed) async => speeds.add(speed);

  @override
  Future<void> setLoopMode(LoopMode mode) async => loops.add(mode);

  @override
  Future<void> setAsset(String assetPath) async {
    setAssetPaths.add(assetPath);
    if (failFirstLoad && setAssetPaths.length == 1) {
      throw StateError('load failed');
    }
  }

  @override
  Future<void> stop() async {}

  Future<void> dispose() => _events.close();
}

void main() {
  test(
    'loadLesson retries the same lesson after a failed asset load',
    () async {
      final engine = _FailThenSucceedEngine();
      addTearDown(engine.dispose);
      final handler = LessonAudioHandler(player: engine);

      await expectLater(handler.loadLesson(1, 'Unu'), throwsStateError);
      expect(handler.loadedLesson, isNull);

      await handler.loadLesson(1, 'Unu');

      expect(engine.setAssetPaths, [
        'assets/audio/01.m4a',
        'assets/audio/01.m4a',
      ]);
      expect(handler.loadedLesson, 1);
    },
  );

  test('setSpeed and setLoop delegate to the engine', () async {
    final engine = _FailThenSucceedEngine();
    addTearDown(engine.dispose);
    final handler = LessonAudioHandler(player: engine);

    await handler.setSpeed(0.5);
    await handler.setLoop(true);
    await handler.setLoop(false);

    expect(engine.speeds, [0.5]);
    expect(engine.loops, [LoopMode.one, LoopMode.off]);
  });

  test('a playback event while paused broadcasts play/stop controls', () async {
    final engine = _FailThenSucceedEngine();
    addTearDown(engine.dispose);
    final handler = LessonAudioHandler(player: engine);
    engine.playing = false;

    engine.emitEvent();
    // Wait for the mapped event, not the seeded (empty-controls) initial state.
    final state = await handler.playbackState.firstWhere(
      (s) => s.controls.isNotEmpty,
    );

    expect(state.controls, contains(MediaControl.play));
    expect(state.controls, isNot(contains(MediaControl.pause)));
    expect(state.playing, isFalse);
  });

  test('a playback event while playing broadcasts pause control and mirrors '
      'completed state and speed', () async {
    final engine = _FailThenSucceedEngine();
    addTearDown(engine.dispose);
    final handler = LessonAudioHandler(player: engine);
    engine.playing = true;
    engine.speed = 0.5;
    engine.processingState = ProcessingState.completed;

    engine.emitEvent();
    final state = await handler.playbackState.firstWhere((s) => s.playing);

    expect(state.controls, contains(MediaControl.pause));
    expect(state.processingState, AudioProcessingState.completed);
    expect(state.speed, 0.5);
  });

  test('loadLesson broadcasts the media item and skips reloading the same '
      'lesson', () async {
    final engine = _FailThenSucceedEngine();
    engine.failFirstLoad = false;
    addTearDown(engine.dispose);
    final handler = LessonAudioHandler(player: engine);

    await handler.loadLesson(1, 'Unu');

    expect(handler.mediaItem.value?.title, 'Unu');
    expect(engine.setAssetPaths, ['assets/audio/01.m4a']);

    // Re-loading the same lesson is a no-op (no second setAsset).
    await handler.loadLesson(1, 'Unu');
    expect(engine.setAssetPaths, ['assets/audio/01.m4a']);
  });
}
