import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:esperanto12/audio/lesson_audio_handler.dart';

import 'support/fake_audio_engine.dart';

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

  group('the end of a lesson', () {
    const end = Duration(seconds: 100);

    test('stops playing, and play starts it over', () async {
      final engine = FakeAudioEngine();
      final handler = LessonAudioHandler(player: engine);
      await handler.loadLesson(1, 'Unu');
      await handler.play();
      engine.reach(ProcessingState.completed, end);
      await pumpEventQueue();
      expect(engine.playing, isFalse);

      engine.calls.clear();
      await handler.play();
      expect(engine.calls, ['seek 0', 'play']);

      engine.calls.clear();
      await handler.pause();
      await handler.play();
      expect(engine.calls, ['pause', 'play']);
    });

    test('play after a move from the end keeps the new place', () async {
      final engine = FakeAudioEngine();
      final handler = LessonAudioHandler(player: engine);
      await handler.loadLesson(1, 'Unu');
      await handler.play();
      engine.reach(ProcessingState.completed, end);
      await pumpEventQueue();

      engine.calls.clear();
      await handler.seek(const Duration(seconds: 40));
      await handler.play();
      expect(engine.calls, ['seek 40', 'play']);
    });

    test('a stopped player starts the finished lesson over', () async {
      final engine = FakeAudioEngine();
      final handler = LessonAudioHandler(player: engine);
      await handler.loadLesson(1, 'Unu');
      await handler.play();
      engine.reach(ProcessingState.completed, end);
      await pumpEventQueue();
      await engine.stop();

      engine.calls.clear();
      await handler.play();
      expect(engine.calls, ['seek 0', 'play']);
    });
  });

  test('stop ends playback and takes the notification away', () async {
    final engine = FakeAudioEngine();
    final handler = LessonAudioHandler(player: engine);
    await handler.loadLesson(1, 'Unu');
    await handler.play();
    await handler.stop();
    expect(engine.playing, isFalse);
    expect(engine.calls.last, 'stop');
    final state = handler.playbackState.value;
    expect(state.processingState, AudioProcessingState.idle);
    expect(state.playing, isFalse);

    await handler.play();
    expect(engine.playing, isTrue);
    expect(handler.playbackState.value.playing, isTrue);
    await handler.pause();
  });

  group('switching lessons', () {
    test('a failed load is not mistaken for the previous lesson', () async {
      final engine = FakeAudioEngine()..broken.add('assets/audio/12.m4a');
      final handler = LessonAudioHandler(player: engine);
      await handler.loadLesson(1, 'Unu');
      await expectLater(handler.loadLesson(12, 'Dek du'), throwsStateError);
      expect(handler.loadedLesson, isNull);

      await handler.loadLesson(1, 'Unu');
      expect(engine.source, 'assets/audio/01.m4a');
      expect(handler.loadedLesson, 1);
    });

    test('going back during a slow load gets the lesson asked for', () async {
      final engine = FakeAudioEngine();
      final handler = LessonAudioHandler(player: engine);
      await handler.loadLesson(1, 'Unu');

      final slow = engine.loading = Completer<void>();
      final twelve = handler.loadLesson(12, 'Dek du');
      expect(handler.loadedLesson, isNull);
      final one = handler.loadLesson(1, 'Unu');
      slow.complete();
      await twelve; // overtaken, which is not an error
      await one;

      expect(engine.source, 'assets/audio/01.m4a');
      expect(handler.loadedLesson, 1);
      expect(handler.mediaItem.value?.title, 'Unu');
    });
  });

  // testWidgets for its fake clock.
  group('remembering the position', () {
    late FakeAudioEngine engine;
    late LessonAudioHandler handler;
    late List<(int, int)> saves;

    // Called from inside each test, so its timer runs on the fake clock.
    void create() {
      engine = FakeAudioEngine();
      saves = [];
      handler = LessonAudioHandler(
        player: engine,
        onPosition: (lesson, seconds) => saves.add((lesson, seconds)),
      );
    }

    Future<void> playing(WidgetTester tester, int lesson, int seconds) async {
      create();
      handler.loadLesson(lesson, 'L');
      await tester.pump();
      engine.reportDuration(const Duration(seconds: 200));
      handler.play();
      engine.position = Duration(seconds: seconds);
      await tester.pump();
      saves.clear();
    }

    testWidgets('a pause from the lock screen or a phone call', (tester) async {
      await playing(tester, 11, 180);
      handler.pause();
      await tester.pump();
      expect(saves, [(11, 180)]);

      handler.play();
      engine.position = const Duration(seconds: 190);
      await tester.pump();
      engine.interrupt();
      await tester.pump();
      expect(saves, [(11, 180), (11, 190)]);
    });

    testWidgets('a stop from the notification', (tester) async {
      await playing(tester, 4, 160);
      unawaited(handler.stop());
      await tester.pump();
      expect(saves, [(4, 160)]);
    });

    testWidgets('while playing, in case the app is killed', (tester) async {
      await playing(tester, 11, 60);
      await tester.pump(const Duration(seconds: 10));
      expect(saves, [(11, 60)]);
      handler.pause();
      await tester.pump();
      saves.clear();
      await tester.pump(const Duration(minutes: 5));
      expect(saves, isEmpty);
    });

    testWidgets('when another lesson replaces a playing one', (tester) async {
      await playing(tester, 3, 75);
      handler.loadLesson(4, 'Kvar');
      await tester.pump();
      expect(saves, [(3, 75)]);
      handler.pause();
      await tester.pump();
    });

    testWidgets('a finished lesson starts from the beginning next time', (
      tester,
    ) async {
      await playing(tester, 11, 150);
      engine.reach(ProcessingState.completed, const Duration(seconds: 200));
      await tester.pump();
      expect(saves, [(11, 0)]);
    });

    testWidgets('nothing is saved while no lesson is loaded', (tester) async {
      create();
      engine.loading = Completer<void>();
      handler.loadLesson(5, 'Kvin');
      handler.play();
      await tester.pump(const Duration(seconds: 30));
      handler.pause();
      await tester.pump();
      expect(saves, isEmpty);
    });
  });
}
