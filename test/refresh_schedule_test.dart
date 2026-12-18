import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';

DateTime day(int y, int m, int d) => DateTime(y, m, d);

void sameDay(DateTime? actual, DateTime expected) {
  expect(actual, isNotNull);
  expect(
    [actual!.year, actual.month, actual.day],
    [expected.year, expected.month, expected.day],
  );
}

void main() {
  test('not done is never due', () {
    const s = LessonReviewState(lesson: 1);
    expect(dueDay(s), isNull);
    expect(dueLessons([s], DateTime(2030)), isEmpty);
  });

  test('due 1, 3, 7, 21 then 60 days', () {
    var s = markDone(3, DateTime(2027, 1, 10, 20));
    final expected = [
      day(2027, 1, 11),
      day(2027, 1, 14),
      day(2027, 1, 21),
      day(2027, 2, 11),
      day(2027, 4, 12),
      day(2027, 6, 11),
    ];
    for (final e in expected) {
      sameDay(dueDay(s), e);
      s = recordRefresh(
        s,
        DateTime(e.year, e.month, e.day, 12),
        wasDue: true,
        missedWords: const [],
        sentenceStart: 0,
      );
    }
  });

  test('due counts calendar days, not 24h blocks', () {
    final s = markDone(1, DateTime(2027, 1, 10, 23, 59));
    sameDay(dueDay(s), day(2027, 1, 11));
    expect(dueLessons([s], DateTime(2027, 1, 11, 0, 1)), [1]);
  });

  test('DST does not shift the due day', () {
    final s = markDone(1, DateTime(2027, 3, 13, 22));
    sameDay(dueDay(s), day(2027, 3, 14));
    final later = recordRefresh(
      s,
      DateTime(2027, 3, 14, 1),
      wasDue: true,
      missedWords: const [],
      sentenceStart: 0,
    );
    sameDay(dueDay(later), day(2027, 3, 17));
  });

  test('clock moved backwards gives nothing due', () {
    final s = markDone(1, DateTime(2027, 5, 1));
    expect(dueLessons([s], DateTime(2027, 4, 1)), isEmpty);
  });

  test('most overdue first, ties by lesson', () {
    final a = markDone(5, DateTime(2027, 1, 1));
    final b = markDone(2, DateTime(2027, 1, 3));
    final c = markDone(4, DateTime(2027, 1, 1));
    expect(dueLessons([a, b, c], DateTime(2027, 1, 10)), [4, 5, 2]);
  });

  test('refresh anyway does not advance the step', () {
    final s = markDone(1, DateTime(2027, 1, 10));
    final r = recordRefresh(
      s,
      DateTime(2027, 1, 10, 18),
      wasDue: false,
      missedWords: const ['kafon'],
      sentenceStart: 4,
      questionId: '01-a',
    );
    expect(r.refreshCount, 0);
    expect(r.missedWords, ['kafon']);
    expect(r.lastSentenceStart, 4);
    expect(r.lastQuestionId, '01-a');
    sameDay(dueDay(r), day(2027, 1, 11));
    final r2 = recordRefresh(
      s,
      DateTime(2027, 1, 12),
      wasDue: false,
      missedWords: const [],
      sentenceStart: 0,
    );
    sameDay(dueDay(r2), day(2027, 1, 13));
  });

  test('staggerLegacy makes the lowest lesson due today', () {
    final now = DateTime(2027, 1, 10, 9);
    final done = staggerLegacy([5, 2, 9], now);
    final due = {
      for (final e in done.entries)
        e.key: dueDay(LessonReviewState(lesson: e.key, doneAt: e.value)),
    };
    sameDay(due[2], day(2027, 1, 10));
    sameDay(due[5], day(2027, 1, 11));
    sameDay(due[9], day(2027, 1, 12));
  });

  test('markNotDone clears the schedule and markDone starts over', () {
    final s = recordRefresh(
      markDone(1, DateTime(2027, 1, 1)),
      DateTime(2027, 1, 2),
      wasDue: true,
      missedWords: const ['x'],
      sentenceStart: 3,
    );
    final cleared = markNotDone(1);
    expect(cleared.doneAt, isNull);
    expect(cleared.refreshCount, 0);
    expect(cleared.lastRefreshAt, isNull);
    expect(cleared.missedWords, isEmpty);
    expect(s.refreshCount, 1);
    expect(markDone(1, DateTime(2027, 2, 1)).refreshCount, 0);
  });

  test('json round-trip', () {
    final s = LessonReviewState(
      lesson: 7,
      doneAt: DateTime(2027, 1, 1, 8),
      refreshCount: 2,
      lastRefreshAt: DateTime(2027, 1, 4, 19),
      missedWords: const ['hundo', 'kato'],
      missedQuestionId: '07-b',
      missedCompleteRow: 3,
      lastSentenceStart: 12,
      lastQuestionId: '07-a',
    );
    final back = LessonReviewState.fromJson(s.toJson());
    expect(back.toJson(), s.toJson());
    expect(back.doneAt, s.doneAt);
  });
}
