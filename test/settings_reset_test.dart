import 'package:esperanto12/audio/lesson_audio_handler.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/data/settings_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/widgets/refresh_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/ui/settings_screen.dart';

import 'support/fake_audio_engine.dart';
import 'support/fake_reminder_scheduler.dart';

void main() {
  test('resetAllData clears all shared preferences keys', () async {
    SharedPreferences.setMockInitialValues({
      'dark': true,
      'course_lang': 'es',
      'lesson_done_1': true,
      'answer_l1_translate_0': 'x',
    });

    await resetAllData();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getKeys(), isEmpty);
  });

  testWidgets('a reset clears the Refresh card and the pending reminder', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scheduler = FakeReminderScheduler();
    await ReviewStore().save(markDone(3, DateTime(2027, 1, 10)));
    await ReviewStore().saveReminder(const ReminderState(enabled: true));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reminderSchedulerProvider.overrideWithValue(scheduler),
          audioHandlerProvider.overrideWithValue(
            LessonAudioHandler(player: FakeAudioEngine()),
          ),
          clockProvider.overrideWithValue(() => DateTime(2027, 1, 20, 10)),
        ],
        child: const MaterialApp(
          home: Column(
            children: [
              Material(child: RefreshCard()),
              Expanded(child: SettingsScreen()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
    bool remindersOn() => tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .any((t) => t.value);
    expect(remindersOn(), isTrue);

    await tester.tap(find.text('Reset all data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(find.text('Start'), findsNothing);
    expect(remindersOn(), isFalse);
    expect(scheduler.calls, ['cancel']);
  });

  testWidgets('a lesson playing during a reset does not save its place again', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'lesson_pos_4': 30});
    rootBundle.clear();
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final engine = FakeAudioEngine();
    final handler = LessonAudioHandler(
      player: engine,
      onPosition: SettingsStore().setLessonPosition,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
          audioHandlerProvider.overrideWithValue(handler),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await handler.loadLesson(4, 'Kvar');
    await handler.play();
    engine.playTo(const Duration(seconds: 60));

    await tester.tap(find.text('Reset all data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(engine.playing, isTrue); // a reset leaves the sound alone

    final preferences = await SharedPreferences.getInstance();
    await tester.pump(const Duration(seconds: 10));
    await handler.pause();
    await tester.pumpAndSettle();
    expect(preferences.getKeys(), isEmpty);

    // Opening the lesson again starts it over and remembers its place.
    await handler.loadLesson(4, 'Kvar');
    expect(engine.position, Duration.zero);
    await handler.play();
    engine.playTo(const Duration(seconds: 20));
    await handler.pause();
    await tester.pumpAndSettle();
    expect(preferences.getInt('lesson_pos_4'), 20);
  });
}
