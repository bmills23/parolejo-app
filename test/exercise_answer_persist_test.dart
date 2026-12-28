import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/exercise_answer_store.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/settings_screen.dart';
import 'package:esperanto12/ui/tabs/exercise_translate_tab.dart';

void main() {
  testWidgets('a previously saved answer is restored into the field', (
    tester,
  ) async {
    // Seed a saved answer for lesson 1, translate exercise, field 0.
    SharedPreferences.setMockInitialValues({'ans_1_translate_0': 'friend'});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ExerciseTranslateTab(
              items: [TranslateItem('amikino', 'friend | female friend')],
              lessonIndex: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('friend'), findsOneWidget); // restored
    expect(find.byIcon(Icons.check), findsOneWidget); // and it's correct
  });

  testWidgets('Translate answers are kept per course language', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await _pumpTranslate(tester, 'en');
    await tester.enterText(find.byType(TextField).first, 'friend');
    await tester.pumpAndSettle();

    await _pumpTranslate(tester, 'de');
    expect(_texts(tester), ['', '']);
    await tester.enterText(find.byType(TextField).first, 'Freund');
    await tester.pumpAndSettle();

    await _pumpTranslate(tester, 'en');
    expect(_texts(tester), ['friend', '']);
    await _pumpTranslate(tester, 'de');
    expect(_texts(tester), ['Freund', '']);
  });

  testWidgets('old answers go to the first language opened, and only to it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'ans_1_translate_0': 'Freund',
      'ans_1_translate_1': 'Hund',
    });

    await _pumpTranslate(tester, 'de');
    expect(_texts(tester), ['Freund', 'Hund']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'ans_de_1_translate_0', 'ans_de_1_translate_1'});

    await _pumpTranslate(tester, 'en');
    expect(_texts(tester), ['', '']);
    await _pumpTranslate(tester, 'de');
    expect(_texts(tester), ['Freund', 'Hund']);
  });

  testWidgets('old answers moved at start stay with the language in use then', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'ans_1_translate_0': 'Freund',
      'ans_12_translate_3': 'Hund',
      'ans_1_complete_0': 'hundo',
      'ans_1_translateAnswer_0': 'Jes',
    });

    // The start of the app, before the learner can change the language.
    await ExerciseAnswerStore().migrateTranslateAnswers('de');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {
      'ans_de_1_translate_0',
      'ans_de_12_translate_3',
      'ans_1_complete_0',
      'ans_1_translateAnswer_0',
    });
    await _pumpTranslate(tester, 'en');
    expect(_texts(tester), ['', '']);
    await _pumpTranslate(tester, 'de');
    expect(_texts(tester), ['Freund', '']);
  });

  test('moving old answers never writes over a newer one', () async {
    SharedPreferences.setMockInitialValues({
      'ans_1_translate_0': 'alt',
      'ans_de_1_translate_0': 'neu',
    });

    await ExerciseAnswerStore().migrateTranslateAnswers('de');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ans_de_1_translate_0'), 'neu');
    expect(prefs.getString('ans_1_translate_0'), 'alt');
  });

  testWidgets('an old answer that was cleared does not come back', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ans_1_translate_0': 'friend'});

    await _pumpTranslate(tester, 'en');
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await _pumpTranslate(tester, 'en');
    expect(_texts(tester), ['', '']);
  });

  testWidgets('a reset clears the answers of every language', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ans_de_1_translate_0': 'Freund',
      'ans_en_1_translate_0': 'friend',
    });

    await resetAllData();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });
}

Future<void> _pumpTranslate(WidgetTester tester, String lang) async {
  // Drop the previous tab first, so each call loads from storage.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [courseLangProvider.overrideWith((ref) => lang)],
      child: MaterialApp(
        home: Scaffold(
          body: ExerciseTranslateTab(
            items: [
              TranslateItem('amiko', 'friend'),
              TranslateItem('hundo', 'dog'),
            ],
            lessonIndex: 1,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _texts(WidgetTester tester) => [
  for (final f in tester.widgetList<TextField>(find.byType(TextField)))
    f.controller!.text,
];
