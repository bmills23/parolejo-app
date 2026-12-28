import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/refresh_screen.dart';
import 'package:esperanto12/ui/widgets/refresh_card.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_clip_player.dart';
import 'support/fake_reminder_scheduler.dart';

// A Wednesday.
final now = DateTime(2027, 1, 20, 10);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  Future<void> pump(
    WidgetTester tester, {
    FakeReminderScheduler? scheduler,
  }) async {
    await tester.binding.setSurfaceSize(const Size(600, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          if (scheduler != null)
            reminderSchedulerProvider.overrideWithValue(scheduler),
          audioHandlerProvider.overrideWithValue(FakeLessonAudioController()),
          wordClipPlayerProvider.overrideWithValue(FakeClipPlayer()),
        ],
        child: MaterialApp(
          home: Scaffold(body: ListView(children: const [RefreshCard()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('hidden when no lesson is done', (tester) async {
    await pump(tester);
    expect(find.textContaining('Refresh'), findsNothing);
    expect(find.textContaining('Next refresh'), findsNothing);
  });

  testWidgets('a due lesson shows Start and opens its refresh', (tester) async {
    await ReviewStore().save(markDone(3, DateTime(2027, 1, 10)));
    await pump(tester);
    expect(find.text('Refresh · 3. En kafejo'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.byType(RefreshScreen), findsOneWidget);
  });

  testWidgets('nothing due shows the day and Refresh anyway', (tester) async {
    await ReviewStore().save(markDone(2, DateTime(2027, 1, 20, 8)));
    await ReviewStore().save(
      recordRefresh(
        markDone(3, DateTime(2027, 1, 18)),
        DateTime(2027, 1, 19),
        wasDue: true,
        missedWords: const [],
        sentenceStart: 0,
      ),
    );
    await pump(tester);
    // Lesson 2 is due tomorrow; lesson 3 on Friday.
    expect(find.text('Next refresh: tomorrow'), findsOneWidget);
    await tester.tap(find.text('Refresh anyway'));
    await tester.pumpAndSettle();
    final screen = tester.widget<RefreshScreen>(find.byType(RefreshScreen));
    expect(screen.lesson, 2);
  });

  testWidgets('a refresh several days away names the weekday', (tester) async {
    await ReviewStore().save(
      recordRefresh(
        markDone(3, DateTime(2027, 1, 18)),
        DateTime(2027, 1, 19),
        wasDue: true,
        missedWords: const [],
        sentenceStart: 0,
      ),
    );
    await pump(tester);
    expect(find.text('Next refresh: Friday'), findsOneWidget);
  });

  testWidgets('paused reminders offer to turn back on', (tester) async {
    await ReviewStore().save(markDone(3, DateTime(2027, 1, 10)));
    await ReviewStore().saveReminder(
      const ReminderState(enabled: true, ignoredCount: 2),
    );
    await pump(tester);
    expect(
      find.text('Reminders paused after two were missed.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Turn back on'));
    await tester.pumpAndSettle();
    expect((await ReviewStore().reminder()).ignoredCount, 0);
    expect(find.text('Reminders paused after two were missed.'), findsNothing);
  });

  for (final grant in [false, true]) {
    testWidgets('turning back on with permission '
        '${grant ? 'granted says nothing' : 'refused says so'}', (
      tester,
    ) async {
      await ReviewStore().save(markDone(3, DateTime(2027, 1, 10)));
      await ReviewStore().saveReminder(
        const ReminderState(enabled: true, ignoredCount: 2),
      );
      await pump(tester, scheduler: FakeReminderScheduler()..grant = grant);
      await tester.tap(find.text('Turn back on'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), grant ? findsNothing : findsOneWidget);
      expect(
        find.text('Reminders blocked. Allow them in phone settings.'),
        grant ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('Refresh anyway skips done dates an update set in the future', (
    tester,
  ) async {
    final store = ReviewStore();
    // Ten lessons finished before 0.7.0: lesson 10 is dated a week from now.
    await store.migrateLegacy({for (var i = 1; i <= 10; i++) i: true}, now);
    await store.save(
      recordRefresh(
        (await store.all())[1]!,
        now,
        wasDue: true,
        missedWords: const [],
        sentenceStart: 0,
      ),
    );
    await store.save(markDone(11, now));
    await pump(tester);
    await tester.tap(find.text('Refresh anyway'));
    await tester.pumpAndSettle();
    final screen = tester.widget<RefreshScreen>(find.byType(RefreshScreen));
    expect(screen.lesson, 11);
  });
}
