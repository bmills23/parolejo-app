import 'package:esperanto12/audio/lesson_audio_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

import 'support/fake_audio_engine.dart';

void main() {
  late FakeAudioEngine engine;
  late LessonAudioHandler handler;
  late List<(int, int)> saves;

  Future<void> playingLesson1() async {
    engine = FakeAudioEngine();
    saves = [];
    handler = LessonAudioHandler(
      player: engine,
      onPosition: (lesson, seconds) => saves.add((lesson, seconds)),
    );
    await handler.loadLesson(1, 'Unu');
    engine.reportDuration(const Duration(seconds: 200));
    await handler.play();
    engine.position = const Duration(seconds: 75);
    await pumpEventQueue();
    engine.calls.clear();
    saves.clear();
  }

  test('opening another lesson pauses the one playing first', () async {
    await playingLesson1();
    await handler.loadLesson(2, 'Du');
    await handler.seek(const Duration(seconds: 30));
    await pumpEventQueue();

    expect(engine.calls, ['pause', 'load 02.m4a', 'seek 30']);
    expect(engine.playing, isFalse);
    expect(handler.loadedLesson, 2);
    expect(saves, [(1, 75)]);
  });

  test('a lesson opened just as another ends does not start', () async {
    await playingLesson1();
    // Still "playing", as in just_audio: the pause at the end comes later.
    engine.reach(ProcessingState.completed, const Duration(seconds: 200));
    expect(engine.playing, isTrue);
    await handler.loadLesson(2, 'Du');
    await pumpEventQueue();

    expect(engine.calls.take(2), ['pause', 'load 02.m4a']);
    expect(engine.calls, isNot(contains('play')));
    expect(engine.playing, isFalse);
    expect(saves, [(1, 0)]);
  });

  test('two lessons opened in a row end on the second', () async {
    await playingLesson1();
    final two = handler.loadLesson(2, 'Du');
    final three = handler.loadLesson(3, 'Tri');
    await Future.wait([two, three]);

    expect(engine.source, 'assets/audio/03.m4a');
    expect(handler.loadedLesson, 3);
    expect(engine.playing, isFalse);
  });

  test('reopening the lesson that is playing leaves it alone', () async {
    await playingLesson1();
    await handler.loadLesson(1, 'Unu');

    expect(engine.calls, isEmpty);
    expect(engine.playing, isTrue);
    await handler.pause();
    await pumpEventQueue();
  });
}
