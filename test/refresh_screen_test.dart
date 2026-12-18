import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/models/word_timings.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/refresh_screen.dart';
import 'package:esperanto12/ui/widgets/clickable_word.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_clip_player.dart';

final now = DateTime(2027, 1, 20, 18);

void main() {
  late FakeLessonAudioController audio;
  late FakeClipPlayer clips;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  Future<void> pump(
    WidgetTester tester, {
    required DateTime doneAt,
    bool noQuestions = false,
    bool remindersAsked = true,
    bool staleDueList = false,
    FakeLessonAudioController? audioController,
  }) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await ReviewStore().save(markDone(3, doneAt));
    if (remindersAsked) {
      await ReviewStore().saveReminder(
        const ReminderState(permissionAsked: true),
      );
    }
    audio = audioController ?? FakeLessonAudioController();
    clips = FakeClipPlayer(log: audio.calls);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioHandlerProvider.overrideWithValue(audio),
          wordClipPlayerProvider.overrideWithValue(clips),
          clockProvider.overrideWithValue(() => now),
          refreshRandomProvider.overrideWith((ref) => Random(1)),
          if (noQuestions)
            refreshQuestionsProvider.overrideWith((ref) async => const {}),
          if (staleDueList)
            dueLessonsProvider.overrideWith((ref) async => const <int>[]),
        ],
        child: const MaterialApp(home: RefreshScreen(lesson: 3)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
  }

  Future<LessonReviewState> saved() async => (await ReviewStore().all())[3]!;

  testWidgets('walks four steps and records the refresh', (tester) async {
    await pump(tester, doneAt: DateTime(2027, 1, 1));
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await next(tester);
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await tester.tap(find.text('Show meaning').first);
    await tester.pumpAndSettle();
    await next(tester);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await next(tester);
    expect(find.text('Step 4 of 4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('option-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final s = await saved();
    expect(s.refreshCount, 1);
    expect(s.lastRefreshAt, now);
    expect(s.missedWords, hasLength(1));
    expect(s.missedCompleteRow, isNotNull);
    expect(s.lastQuestionId, isNotNull);
  });

  testWidgets('three steps when the lesson has no questions', (tester) async {
    await pump(tester, doneAt: DateTime(2027, 1, 1), noQuestions: true);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await next(tester);
    await next(tester);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final s = await saved();
    expect(s.refreshCount, 1);
    expect(s.lastQuestionId, isNull);
  });

  testWidgets('listen pauses lesson audio before the segment', (tester) async {
    await pump(tester, doneAt: DateTime(2027, 1, 1));
    final pause = audio.calls.indexOf('pause');
    final segment = audio.calls.indexWhere(
      (c) => c.startsWith('assets/audio/03.m4a'),
    );
    expect(pause, isNonNegative);
    expect(segment, greaterThan(pause));
  });

  testWidgets('the highlight follows the sentence and clears at its end', (
    tester,
  ) async {
    await pump(tester, doneAt: DateTime(2027, 1, 1));
    final span = tester
        .state<RefreshScreenState>(find.byType(RefreshScreen))
        .plan!
        .listen;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RefreshScreen)),
    );
    final WordTimings timings = await container.read(
      wordTimingsProvider(3).future,
    );
    final highlighted = find.descendant(
      of: find.byType(ClickableWord),
      matching: find.byType(DecoratedBox),
    );
    final first = timings.words[span.start];
    clips.positions.add(first.start + (first.end - first.start) ~/ 2);
    await tester.pump();
    await tester.pump();
    expect(highlighted, findsOneWidget);
    clips.positions.add(timings.words[span.end].end);
    await tester.pump();
    await tester.pump();
    expect(highlighted, findsNothing);
  });

  testWidgets('leaving stops the segment and saves nothing', (tester) async {
    await pump(tester, doneAt: DateTime(2027, 1, 1));
    await tester.pumpWidget(const SizedBox());
    expect(clips.calls, contains('stop'));
    final s = await saved();
    expect(s.lastRefreshAt, isNull);
    expect(s.refreshCount, 0);
  });

  testWidgets('a correct ending is not saved as missed', (tester) async {
    await pump(tester, doneAt: DateTime(2027, 1, 1), noQuestions: true);
    await next(tester);
    await next(tester);
    final fields = find.byType(TextField);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RefreshScreen)),
    );
    final lesson = await container.read(lessonProvider(3).future);
    final row =
        lesson.complete[tester
            .state<RefreshScreenState>(find.byType(RefreshScreen))
            .plan!
            .completeRow!];
    final blanks = row.segments.where((s) => s.isBlank).toList();
    for (var i = 0; i < blanks.length; i++) {
      await tester.enterText(fields.at(i), blanks[i].solvo.split(' | ').first);
    }
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect((await saved()).missedCompleteRow, isNull);
  });

  testWidgets('a due lesson counts as due even if the cached list is old', (
    tester,
  ) async {
    await pump(
      tester,
      doneAt: DateTime(2027, 1, 1),
      noQuestions: true,
      staleDueList: true,
    );
    await next(tester);
    await next(tester);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect((await saved()).refreshCount, 1);
  });

  testWidgets('the first finished refresh offers reminders once', (
    tester,
  ) async {
    await pump(
      tester,
      doneAt: DateTime(2027, 1, 1),
      noQuestions: true,
      remindersAsked: false,
    );
    await next(tester);
    await next(tester);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Refresh reminders'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect((await ReviewStore().reminder()).permissionAsked, isTrue);
    expect((await saved()).refreshCount, 1);
  });

  testWidgets('leaving while lesson audio pauses plays nothing after', (
    tester,
  ) async {
    final slow = _SlowPauseAudio();
    await pump(tester, doneAt: DateTime(2027, 1, 1), audioController: slow);
    await tester.pumpWidget(const SizedBox());
    slow.release.complete();
    await tester.pumpAndSettle();
    final stop = clips.calls.indexOf('stop');
    expect(stop, isNonNegative);
    expect(
      clips.calls.skip(stop + 1).where((c) => c.startsWith('assets/audio')),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('refresh anyway on a lesson not due keeps refreshCount', (
    tester,
  ) async {
    await pump(tester, doneAt: DateTime(2027, 1, 20, 9));
    await next(tester);
    await next(tester);
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await next(tester);
    await tester.tap(find.byKey(const ValueKey('option-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final s = await saved();
    expect(s.refreshCount, 0);
    expect(s.lastRefreshAt, now);
  });
}

/// Lesson audio whose pause() waits until [release] completes.
class _SlowPauseAudio extends FakeLessonAudioController {
  final release = Completer<void>();

  @override
  Future<void> pause() async {
    calls.add('pause');
    await release.future;
  }
}
