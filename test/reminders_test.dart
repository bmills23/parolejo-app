import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/refresh_screen.dart';
import 'package:esperanto12/ui/settings_screen.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_reminder_scheduler.dart';

final now = DateTime(2027, 1, 20, 10);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeReminderScheduler scheduler;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    scheduler = FakeReminderScheduler();
  });

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        reminderSchedulerProvider.overrideWithValue(scheduler),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> remindersOn() => ReviewStore().saveReminder(
    const ReminderState(enabled: true, permissionAsked: true),
  );

  group('controller', () {
    test(
      'done schedules one reminder for tomorrow 19:00 with the lesson title',
      () async {
        await remindersOn();
        await container()
            .read(refreshControllerProvider)
            .setLessonDone(1, true);
        // The new reminder replaces the old one; nothing is cancelled first.
        expect(scheduler.calls, ['schedule']);
        final s = scheduler.scheduled.single;
        expect(s.at, DateTime(2027, 1, 21, 19));
        expect(s.lesson, 1);
        expect(s.title, 'Refresh · 1. Amiko Marko');
        // The lesson picture makes the reminder larger than a line of text.
        expect(s.picture, isNotNull);
        expect(s.picture!.length, greaterThan(1000));
        expect(s.body.split(' ').length, inInclusiveRange(4, 12));
      },
    );

    test('marking the first lesson done asks once', () async {
      final c = container();
      var asked = 0;
      Future<bool> ask() async {
        asked++;
        return true;
      }

      await c
          .read(refreshControllerProvider)
          .setLessonDone(1, true, askReminders: ask);
      await c
          .read(refreshControllerProvider)
          .setLessonDone(2, true, askReminders: ask);
      expect(asked, 1);
      expect(scheduler.calls.where((x) => x == 'request'), hasLength(1));
      final r = await ReviewStore().reminder();
      expect(r.enabled, isTrue);
      expect(r.permissionAsked, isTrue);
      expect(scheduler.scheduled, isNotEmpty);
    });

    test('declining leaves reminders off and asks no more', () async {
      final c = container();
      var asked = 0;
      Future<bool> ask() async {
        asked++;
        return false;
      }

      await c
          .read(refreshControllerProvider)
          .setLessonDone(1, true, askReminders: ask);
      await c
          .read(refreshControllerProvider)
          .setLessonDone(2, true, askReminders: ask);
      expect(asked, 1);
      expect(scheduler.calls, isNot(contains('request')));
      expect(scheduler.scheduled, isEmpty);
      expect((await ReviewStore().reminder()).enabled, isFalse);
    });

    test('the system refusing permission leaves reminders off', () async {
      scheduler.grant = false;
      await container()
          .read(refreshControllerProvider)
          .setLessonDone(1, true, askReminders: () async => true);
      expect((await ReviewStore().reminder()).enabled, isFalse);
      expect(scheduler.scheduled, isEmpty);
    });

    test('changing the reminder time reschedules', () async {
      await remindersOn();
      await ReviewStore().save(markDone(1, DateTime(2027, 1, 20, 9)));
      await container().read(refreshControllerProvider).setReminderTime(8 * 60);
      expect(scheduler.scheduled.last.at, DateTime(2027, 1, 21, 8));
      expect((await ReviewStore().reminder()).minutesOfDay, 480);
    });

    test('turning reminders off cancels', () async {
      await remindersOn();
      await ReviewStore().save(markDone(1, DateTime(2027, 1, 20, 9)));
      await container()
          .read(refreshControllerProvider)
          .setRemindersEnabled(false);
      expect(scheduler.calls.last, 'cancel');
      expect(scheduler.scheduled, isEmpty);
    });

    test(
      'turning reminders on asks for permission and resets the count',
      () async {
        await ReviewStore().saveReminder(const ReminderState(ignoredCount: 2));
        await container()
            .read(refreshControllerProvider)
            .setRemindersEnabled(true);
        expect(scheduler.calls.first, 'request');
        final r = await ReviewStore().reminder();
        expect(r.enabled, isTrue);
        expect(r.ignoredCount, 0);
      },
    );
  });

  test('finishing a refresh takes the shown reminder away', () async {
    await remindersOn();
    await ReviewStore().save(
      recordRefresh(
        markDone(3, DateTime(2027, 1, 10)),
        now,
        wasDue: true,
        missedWords: const [],
        sentenceStart: 0,
      ),
    );
    await container().read(refreshControllerProvider).afterRefresh();
    // Scheduling alone replaces only the pending one.
    expect(scheduler.calls, ['cancel', 'schedule']);
  });

  test('a reminder setting saved during the prompt is kept', () async {
    await container()
        .read(refreshControllerProvider)
        .setLessonDone(
          1,
          true,
          askReminders: () async {
            // Something else (a resume) saves reminder state meanwhile.
            final store = ReviewStore();
            await store.saveReminder(
              (await store.reminder()).copyWith(minutesOfDay: 480),
            );
            return true;
          },
        );
    expect((await ReviewStore().reminder()).minutesOfDay, 480);
  });

  test('turning reminders on reports a refused permission', () async {
    scheduler.grant = false;
    final granted = await container()
        .read(refreshControllerProvider)
        .setRemindersEnabled(true);
    expect(granted, isFalse);
  });

  group('app', () {
    testWidgets('lesson screen shows the reminder explainer once', (
      tester,
    ) async {
      await pumpAppFlow(
        tester,
        overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
      );
      await tester.tap(find.text('Amiko Marko'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mark lesson done'));
      await tester.pumpAndSettle();
      expect(find.text('Refresh reminders'), findsOneWidget);
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(scheduler.calls, contains('request'));
      expect((await ReviewStore().reminder()).enabled, isTrue);
      await tester.tap(find.byTooltip('Mark not done'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mark lesson done'));
      await tester.pumpAndSettle();
      expect(find.text('Refresh reminders'), findsNothing);
    });

    testWidgets('a tap on a done lesson opens its refresh', (tester) async {
      await ReviewStore().save(markDone(3, DateTime(2027, 1, 1)));
      await pumpAppFlow(
        tester,
        overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
      );
      scheduler.tap(3);
      await tester.pumpAndSettle();
      expect(find.byType(RefreshScreen), findsOneWidget);
    });

    testWidgets('a tap on a lesson not done stays on Home', (tester) async {
      await pumpAppFlow(
        tester,
        overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
      );
      scheduler.tap(5);
      await tester.pumpAndSettle();
      expect(find.byType(RefreshScreen), findsNothing);
    });

    testWidgets('launching from a reminder opens the refresh', (tester) async {
      await ReviewStore().save(markDone(3, DateTime(2027, 1, 1)));
      scheduler.launch = 3;
      await pumpAppFlow(
        tester,
        overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
      );
      expect(find.byType(RefreshScreen), findsOneWidget);
    });

    // Android can open a new screen on an app that is still running, for
    // instance while a paused lesson keeps its media notification.
    testWidgets('a reminder that brings back a running app opens the refresh', (
      tester,
    ) async {
      await ReviewStore().save(markDone(3, DateTime(2027, 1, 1)));
      await pumpAppFlow(
        tester,
        overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
      );
      expect(find.byType(RefreshScreen), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      scheduler.launch = 3;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(RefreshScreen), findsOneWidget);
    });

    testWidgets('start and resume reschedule', (tester) async {
      await pumpAppFlow(
        tester,
        overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
      );
      expect(scheduler.calls, contains('cancel'));
      scheduler.calls.clear();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(scheduler.calls, contains('cancel'));
    });

    testWidgets('a new day on resume makes a lesson due on Home', (
      tester,
    ) async {
      var clock = DateTime(2027, 1, 20, 10);
      await ReviewStore().save(markDone(3, DateTime(2027, 1, 20, 9)));
      await pumpAppFlow(
        tester,
        overrides: [
          reminderSchedulerProvider.overrideWithValue(scheduler),
          clockProvider.overrideWithValue(() => clock),
        ],
      );
      expect(find.text('Next refresh: tomorrow'), findsOneWidget);
      clock = DateTime(2027, 1, 21, 19);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Refresh · 3. En kafejo'), findsOneWidget);
    });

    testWidgets('a refused permission in Settings says where to fix it', (
      tester,
    ) async {
      scheduler.grant = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh reminders'));
      await tester.pumpAndSettle();
      expect(
        find.text('Reminders blocked. Allow them in phone settings.'),
        findsOneWidget,
      );
    });

    Future<void> pumpSettings(WidgetTester tester, {required bool dev}) async {
      await tester.binding.setSurfaceSize(const Size(800, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            reminderSchedulerProvider.overrideWithValue(scheduler),
            clockProvider.overrideWithValue(() => now),
            showDevToolsProvider.overrideWithValue(dev),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('development builds can send a test reminder in a minute', (
      tester,
    ) async {
      await ReviewStore().save(markDone(3, DateTime(2027, 1, 19)));
      await pumpSettings(tester, dev: true);
      await tester.tap(find.text('Send a test reminder in one minute'));
      await tester.pumpAndSettle();
      final s = scheduler.scheduled.single;
      expect(s.at, now.add(const Duration(minutes: 1)));
      expect(s.lesson, 3);
      expect(s.title, 'Refresh · 3. En kafejo');
      expect(s.picture, isNotNull);
    });

    testWidgets('the test reminder asks for a finished lesson first', (
      tester,
    ) async {
      await pumpSettings(tester, dev: true);
      await tester.tap(find.text('Send a test reminder in one minute'));
      await tester.pumpAndSettle();
      expect(scheduler.scheduled, isEmpty);
      expect(find.textContaining('Mark a lesson done first'), findsOneWidget);
    });

    testWidgets('release builds have no test reminder row', (tester) async {
      await pumpSettings(tester, dev: false);
      expect(find.text('Send a test reminder in one minute'), findsNothing);
    });

    testWidgets('settings toggle and time', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reminder time'), findsOneWidget);
      expect(find.text('19:00'), findsOneWidget);
      await tester.tap(find.text('Refresh reminders'));
      await tester.pumpAndSettle();
      expect(scheduler.calls, contains('request'));
      expect((await ReviewStore().reminder()).enabled, isTrue);
    });
  });
}
