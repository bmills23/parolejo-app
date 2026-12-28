import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/refresh_screen.dart';
import 'package:esperanto12/ui/tabs/exercise_complete_tab.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_clip_player.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  testWidgets('a field says right or wrong once something is typed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerField(controller: controller, solvo: 'domo'),
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('right|wrong')), findsNothing);

    await tester.enterText(find.byType(TextField), 'dom');
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('wrong')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('right')), findsNothing);

    await tester.enterText(find.byType(TextField), 'domo');
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('right')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('wrong')), findsNothing);
    handle.dispose();
  });

  testWidgets('each blank of a row with several has its own name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ExerciseCompleteTab(
              lessonIndex: 1,
              rows: [
                CompleteRow([
                  CompleteSegment(isBlank: false, text: 'La '),
                  CompleteSegment(isBlank: true, solvo: 'amiko'),
                  CompleteSegment(isBlank: false, text: ' kaj '),
                  CompleteSegment(isBlank: true, solvo: 'hundo'),
                ]),
                CompleteRow([
                  CompleteSegment(isBlank: false, text: 'Li '),
                  CompleteSegment(isBlank: true, solvo: 'estas'),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = [
      for (final node
          in find.semantics.byFlag(SemanticsFlag.isTextField).evaluate())
        node.label,
    ];
    expect(fields, hasLength(3));
    expect(fields[0], contains('Blank 1 of 2'));
    expect(fields[1], contains('Blank 2 of 2'));
    expect(fields[2], isNot(contains('Blank')));
    expect(fields[2], contains('Li'));
    // Nothing new on screen.
    expect(find.textContaining('Blank '), findsNothing);
    handle.dispose();
  });

  testWidgets('the Refresh question marks the options right and wrong', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await ReviewStore().save(markDone(3, DateTime(2027, 1, 1)));
    await ReviewStore().saveReminder(
      const ReminderState(permissionAsked: true),
    );
    final audio = FakeLessonAudioController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioHandlerProvider.overrideWithValue(audio),
          wordClipPlayerProvider.overrideWithValue(
            FakeClipPlayer(log: audio.calls),
          ),
          clockProvider.overrideWithValue(() => DateTime(2027, 1, 20, 18)),
          refreshRandomProvider.overrideWith((ref) => Random(1)),
        ],
        child: const MaterialApp(home: RefreshScreen(lesson: 3)),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    final question = tester
        .state<RefreshScreenState>(find.byType(RefreshScreen))
        .plan!
        .question!;
    final wrongOption = question.answer == 0 ? 1 : 0;
    await tester.tap(find.byKey(ValueKey('option-$wrongOption')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Icon>(find.byIcon(Icons.check_circle)).semanticLabel,
      'right',
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.cancel)).semanticLabel,
      'wrong',
    );
    expect(find.bySemanticsLabel(RegExp('right')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('wrong')), findsOneWidget);
    handle.dispose();
  });
}
