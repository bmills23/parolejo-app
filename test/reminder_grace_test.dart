import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/state/refresh_providers.dart';

import 'support/fake_reminder_scheduler.dart';

/// Android may deliver a reminder late, so the hour after its time does not
/// count as ignoring it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pending = DateTime(2027, 1, 11, 19);
  final done = markDone(3, DateTime(2027, 1, 10, 20));
  final waiting = ReminderState(
    enabled: true,
    permissionAsked: true,
    lastScheduledAt: pending,
  );

  ReminderPlan plan(DateTime now, {LessonReviewState? lesson}) =>
      planReminder(state: waiting, lessons: [lesson ?? done], now: now);

  test('five minutes late is not ignored and keeps the reminder', () {
    final p = plan(DateTime(2027, 1, 11, 19, 5));
    expect(p.state.ignoredCount, 0);
    expect(p.state.lastScheduledAt, pending);
    expect(p.at, pending);
  });

  test('an hour and a minute late is ignored', () {
    final p = plan(DateTime(2027, 1, 11, 20, 1));
    expect(p.state.ignoredCount, 1);
    expect(p.state.lastIgnoredAt, pending);
    expect(p.at, DateTime(2027, 1, 13, 19));
  });

  test('a refresh inside the hour answers the reminder', () {
    final now = DateTime(2027, 1, 11, 19, 20);
    final p = plan(
      now,
      lesson: recordRefresh(
        done,
        now,
        wasDue: true,
        missedWords: const [],
        sentenceStart: 0,
      ),
    );
    expect(p.state.ignoredCount, 0);
    expect(p.at!.isAfter(now), isTrue);
  });

  test('reminders turned off inside the hour stop at once', () {
    final p = planReminder(
      state: waiting.copyWith(enabled: false),
      lessons: [done],
      now: DateTime(2027, 1, 11, 19, 5),
    );
    expect(p.at, isNull);
    expect(p.state.lastScheduledAt, isNull);
  });

  group('controller', () {
    late FakeReminderScheduler scheduler;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      rootBundle.clear();
      scheduler = FakeReminderScheduler();
      container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => DateTime(2027, 1, 11, 19, 5)),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
      );
      addTearDown(container.dispose);
      await ReviewStore().save(done);
      await ReviewStore().saveReminder(waiting);
    });

    test('opening inside the hour leaves the alarm alone', () async {
      await container.read(refreshControllerProvider).reschedule();
      expect(scheduler.calls, isEmpty);
      expect((await ReviewStore().reminder()).lastScheduledAt, pending);
    });

    test('a reminder already delivered gets a next one', () async {
      scheduler.pending = false;
      await container.read(refreshControllerProvider).reschedule();
      expect(scheduler.scheduled.single.at, DateTime(2027, 1, 13, 19));
      final r = await ReviewStore().reminder();
      expect(r.ignoredCount, 1);
      expect(r.lastIgnoredAt, pending);
      expect(r.lastScheduledAt, DateTime(2027, 1, 13, 19));
    });

    test('a new time picked inside the hour is used', () async {
      await container.read(refreshControllerProvider).setReminderTime(20 * 60);
      expect(scheduler.scheduled.single.at, DateTime(2027, 1, 11, 20));
      expect((await ReviewStore().reminder()).ignoredCount, 0);
    });
  });
}
