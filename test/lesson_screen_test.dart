import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/audio/lesson_audio_controller.dart';
import 'package:esperanto12/data/progress_store.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/ui/lesson_screen.dart';

class _FakeProgressStore extends ProgressStore {
  final done = <int, bool>{};

  @override
  Future<void> markLessonDone(int index, bool done) async {
    this.done[index] = done;
  }

  @override
  Future<bool> isLessonDone(int index) async => done[index] ?? false;

  @override
  Future<void> setLastLesson(int index) async {}

  @override
  Future<int?> lastLesson() async => null;

  @override
  Future<void> setLessonTab(int lesson, int tab) async {}

  @override
  Future<int> lessonTab(int lesson) async => 0;
}

class _FakeAudioController implements LessonAudioController {
  @override
  Stream<Duration> get wordPositionStream => const Stream.empty();

  @override
  int? loadedLesson;

  @override
  Stream<Duration?> get durationStream => const Stream.empty();

  @override
  Stream<bool> get playingStream => const Stream.empty();

  @override
  Stream<Duration> get positionStream => const Stream.empty();

  @override
  Duration get position => Duration.zero;

  @override
  Stream<double> get speedStream => const Stream.empty();

  @override
  Stream<bool> get loopStream => const Stream.empty();

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> setLoop(bool loop) async {}

  @override
  Future<void> loadLesson(int index, String title) async {
    loadedLesson = index;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> seek(Duration position) async {}
}

Lesson _lesson(int index) => Lesson.fromJson({
  'index': index,
  'titleText': 'L$index',
  'grammar': '',
  'title': [],
  'paragraphs': const [],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

void main() {
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('marking a lesson done refreshes the aggregate done map', (
    tester,
  ) async {
    final store = _FakeProgressStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          progressStoreProvider.overrideWithValue(store),
          lessonProvider.overrideWith((ref, index) async => _lesson(index)),
          vocabProvider.overrideWith(
            (ref) async => const <String, List<String>>{},
          ),
          audioHandlerProvider.overrideWithValue(_FakeAudioController()),
          wordAudioProvider.overrideWith(
            (ref) async => const <String, String>{},
          ),
        ],
        child: const MaterialApp(home: LessonScreen(index: 1)),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(LessonScreen)),
      listen: false,
    );
    expect(
      await container.read(lessonDoneMapProvider.future),
      containsPair(1, false),
    );

    await tester.tap(find.byTooltip('Mark lesson done'));
    await tester.pumpAndSettle();
    // The first lesson marked done offers refresh reminders once.
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(
      await container.read(lessonDoneMapProvider.future),
      containsPair(1, true),
    );
    expect(
      (await container.read(reviewStatesProvider.future))[1]?.doneAt,
      isNotNull,
    );

    await tester.tap(find.byTooltip('Mark not done'));
    await tester.pumpAndSettle();
    expect(
      (await container.read(reviewStatesProvider.future))[1]?.doneAt,
      isNull,
    );
  });
}
