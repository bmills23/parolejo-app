import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';

const on = ReminderState(enabled: true);

void main() {
  // Lesson 3 done 2027-01-10 at 20:00: due 2027-01-11.
  final done = markDone(3, DateTime(2027, 1, 10, 20));

  test('defaults: off, 19:00, nothing ignored', () {
    const s = ReminderState();
    expect(s.enabled, isFalse);
    expect(s.minutesOfDay, 19 * 60);
    expect(s.ignoredCount, 0);
    expect(s.permissionAsked, isFalse);
  });

  test('schedules on the due day at 19:00', () {
    final p = planReminder(
      state: on,
      lessons: [done],
      now: DateTime(2027, 1, 10, 21),
    );
    expect(p.at, DateTime(2027, 1, 11, 19));
    expect(p.lesson, 3);
    expect(p.state.lastScheduledAt, DateTime(2027, 1, 11, 19));
  });

  test('overdue and before the time today schedules today', () {
    final p = planReminder(
      state: on,
      lessons: [done],
      now: DateTime(2027, 1, 15, 9),
    );
    expect(p.at, DateTime(2027, 1, 15, 19));
  });

  test('overdue and after the time schedules tomorrow', () {
    final p = planReminder(
      state: on,
      lessons: [done],
      now: DateTime(2027, 1, 15, 20),
    );
    expect(p.at, DateTime(2027, 1, 16, 19));
  });

  test('ignored once then two days later', () {
    final s = on.copyWith(lastScheduledAt: DateTime(2027, 1, 11, 19));
    final p = planReminder(
      state: s,
      lessons: [done],
      now: DateTime(2027, 1, 12, 9),
    );
    expect(p.state.ignoredCount, 1);
    expect(p.at, DateTime(2027, 1, 13, 19));
  });

  test('ignored twice stops', () {
    final first = planReminder(
      state: on.copyWith(lastScheduledAt: DateTime(2027, 1, 11, 19)),
      lessons: [done],
      now: DateTime(2027, 1, 12, 9),
    );
    final second = planReminder(
      state: first.state,
      lessons: [done],
      now: DateTime(2027, 1, 14, 8),
    );
    expect(second.state.ignoredCount, 2);
    expect(second.at, isNull);
    expect(second.stopped, isTrue);
  });

  test('a refresh after the reminder resets the count', () {
    final refreshed = recordRefresh(
      done,
      DateTime(2027, 1, 11, 19, 30),
      wasDue: true,
      missedWords: const [],
      sentenceStart: 0,
    );
    final p = planReminder(
      state: on.copyWith(
        ignoredCount: 1,
        lastScheduledAt: DateTime(2027, 1, 11, 19),
      ),
      lessons: [refreshed],
      now: DateTime(2027, 1, 12, 9),
    );
    expect(p.state.ignoredCount, 0);
    // Next due: 3 days after the refresh.
    expect(p.at, DateTime(2027, 1, 14, 19));
  });

  test('a refresh after an ignored reminder resets the count', () {
    final first = planReminder(
      state: on.copyWith(lastScheduledAt: DateTime(2027, 1, 11, 19)),
      lessons: [done],
      now: DateTime(2027, 1, 12, 9),
    );
    final refreshed = recordRefresh(
      done,
      DateTime(2027, 1, 12, 10),
      wasDue: true,
      missedWords: const [],
      sentenceStart: 0,
    );
    final p = planReminder(
      state: first.state,
      lessons: [refreshed],
      now: DateTime(2027, 1, 12, 11),
    );
    expect(p.state.ignoredCount, 0);
    expect(p.at, DateTime(2027, 1, 15, 19));
  });

  test('disabled schedules nothing', () {
    final p = planReminder(
      state: const ReminderState(),
      lessons: [done],
      now: DateTime(2027, 1, 15, 9),
    );
    expect(p.at, isNull);
  });

  test('nothing done schedules nothing', () {
    final p = planReminder(
      state: on,
      lessons: const [LessonReviewState(lesson: 1)],
      now: DateTime(2027, 1, 15, 9),
    );
    expect(p.at, isNull);
    expect(p.lesson, isNull);
  });

  test('re-planning before the reminder fires is idempotent', () {
    final now = DateTime(2027, 1, 10, 21);
    final a = planReminder(state: on, lessons: [done], now: now);
    final b = planReminder(state: a.state, lessons: [done], now: now);
    expect(b.at, a.at);
    expect(b.state.ignoredCount, 0);
  });

  test('earliest due lesson wins', () {
    final other = markDone(1, DateTime(2027, 1, 5));
    final p = planReminder(
      state: on,
      lessons: [done, other],
      now: DateTime(2027, 1, 7, 9),
    );
    expect(p.lesson, 1);
  });

  test('json round-trip', () {
    final s = on.copyWith(
      minutesOfDay: 8 * 60 + 30,
      ignoredCount: 1,
      lastScheduledAt: DateTime(2027, 1, 2, 8, 30),
      lastIgnoredAt: DateTime(2027, 1, 1, 8, 30),
      permissionAsked: true,
    );
    expect(ReminderState.fromJson(s.toJson()).toJson(), s.toJson());
  });
}
