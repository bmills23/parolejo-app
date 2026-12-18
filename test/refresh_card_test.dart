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

// A Wednesday.
final now = DateTime(2027, 1, 20, 10);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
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
}
