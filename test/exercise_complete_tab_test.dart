import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/exercise_answer_store.dart';
import 'package:esperanto12/logic/synonym_index.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/tabs/exercise_complete_tab.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('each sentence shows its translation underneath', (tester) async {
    await _pumpCompleteTab(tester, [
      CompleteRow([
        CompleteSegment(isBlank: true, solvo: 'Li'),
        CompleteSegment(isBlank: false, text: ' sidas.'),
      ], translation: 'He sits.'),
      CompleteRow([CompleteSegment(isBlank: true, solvo: 'Ŝi')]),
    ]);
    expect(find.text('He sits.'), findsOneWidget);
  });

  test('a row reads its translation from JSON, if any', () {
    final row = CompleteRow.fromJson({
      'segments': [
        {'kind': 'blank', 'solvo': 'Li'},
      ],
      'translation': 'He',
    });
    expect(row.translation, 'He');
    expect(CompleteRow.fromJson({'segments': const []}).translation, isNull);
  });

  testWidgets('multiple blanks keep controller order mapped to solutions', (
    tester,
  ) async {
    await _pumpCompleteTab(tester, _completeRows());

    final answerFields = find.byType(AnswerField);
    expect(answerFields, findsNWidgets(3));
    expect(tester.widget<AnswerField>(answerFields.at(0)).solvo, 'amiko');
    expect(tester.widget<AnswerField>(answerFields.at(1)).solvo, 'lernantino');
    expect(tester.widget<AnswerField>(answerFields.at(2)).solvo, 'ĉambro');

    await tester.enterText(find.byType(TextField).at(0), 'amiko');
    await tester.pump();
    _expectFieldResult(0, Icons.check);
    _expectFieldResult(1, Icons.close);
    _expectFieldResult(2, Icons.close);

    await tester.enterText(find.byType(TextField).at(1), 'amiko');
    await tester.pump();
    _expectFieldResult(1, Icons.close);

    await tester.enterText(find.byType(TextField).at(1), 'lernantino');
    await tester.pump();
    _expectFieldResult(1, Icons.check);

    await tester.enterText(find.byType(TextField).at(2), 'malĝusta');
    await tester.pump();
    _expectFieldResult(2, Icons.close);

    await tester.enterText(find.byType(TextField).at(2), 'ĉambro');
    await tester.pump();
    _expectFieldResult(2, Icons.check);
    expect(find.byIcon(Icons.check), findsNWidgets(3));
  });

  testWidgets(
    'Solvu fills each blank with its solution and Forigu clears them',
    (tester) async {
      await _pumpCompleteTab(tester, _completeRows());

      await tester.tap(find.text('Solvu'));
      await tester.pumpAndSettle();
      expect(_fieldText(tester, 0), 'amiko');
      expect(_fieldText(tester, 1), 'lernantino');
      expect(_fieldText(tester, 2), 'ĉambro');
      expect(find.byIcon(Icons.check), findsNWidgets(3));

      await tester.tap(find.text('Forigu'));
      await tester.pumpAndSettle();
      expect(_fieldText(tester, 0), isEmpty);
      expect(_fieldText(tester, 1), isEmpty);
      expect(_fieldText(tester, 2), isEmpty);
      expect(find.byIcon(Icons.close), findsNWidgets(3));
    },
  );

  testWidgets('saved answer is restored after rebuilding the tab', (
    tester,
  ) async {
    final store = ExerciseAnswerStore();
    SharedPreferences.setMockInitialValues({
      store.answerKey(4, 'complete', 1): 'lernantino',
    });

    await _pumpCompleteTab(tester, _completeRows(), lessonIndex: 4);
    expect(_fieldText(tester, 1), 'lernantino');
    _expectFieldResult(1, Icons.check);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _pumpCompleteTab(tester, _completeRows(), lessonIndex: 4);
    expect(_fieldText(tester, 1), 'lernantino');
    _expectFieldResult(1, Icons.check);
  });

  testWidgets('semantic matching applies only to standalone complete blanks', (
    tester,
  ) async {
    final synonyms = parseSynonymGroups('[["hospitalo","malsanulejo"]]');

    await _pumpCompleteTabWithSynonyms(tester, [
      CompleteRow([
        CompleteSegment(isBlank: false, text: 'La '),
        CompleteSegment(isBlank: true, solvo: 'hospitalo'),
        CompleteSegment(isBlank: false, text: ' estas apud la '),
        CompleteSegment(isBlank: true, solvo: 'hospitalo'),
        CompleteSegment(isBlank: false, text: 'j.'),
      ]),
    ], synonyms);

    await tester.enterText(find.byType(TextField).at(0), 'malsanulejo');
    await tester.pump();
    _expectFieldResult(0, Icons.check);

    await tester.enterText(find.byType(TextField).at(1), 'malsanulejo');
    await tester.pump();
    _expectFieldResult(1, Icons.close);
  });

  testWidgets('embedded morpheme complete blank stays exact', (tester) async {
    // san/bon are grouped, to prove an embedded blank still ignores synonyms.
    final synonyms = parseSynonymGroups('[["san","bon"]]');

    await _pumpCompleteTabWithSynonyms(tester, [
      CompleteRow([
        CompleteSegment(isBlank: false, text: 'mal'),
        CompleteSegment(isBlank: true, solvo: 'san'),
        CompleteSegment(isBlank: false, text: 'a'),
      ]),
    ], synonyms);

    await tester.enterText(find.byType(TextField).at(0), 'bon');
    await tester.pump();
    _expectFieldResult(0, Icons.close);

    await tester.enterText(find.byType(TextField).at(0), 'san');
    await tester.pump();
    _expectFieldResult(0, Icons.check);
  });
}

List<CompleteRow> _completeRows() => [
  CompleteRow([
    CompleteSegment(isBlank: false, text: 'La '),
    CompleteSegment(isBlank: true, solvo: 'amiko'),
    CompleteSegment(isBlank: false, text: ' kaj '),
    CompleteSegment(isBlank: true, solvo: 'lernantino'),
    CompleteSegment(isBlank: false, text: ' estas en la '),
    CompleteSegment(isBlank: true, solvo: 'ĉambro'),
    CompleteSegment(isBlank: false, text: '.'),
  ]),
];

Future<void> _pumpCompleteTab(
  WidgetTester tester,
  List<CompleteRow> rows, {
  int lessonIndex = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: ExerciseCompleteTab(rows: rows, lessonIndex: lessonIndex),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpCompleteTabWithSynonyms(
  WidgetTester tester,
  List<CompleteRow> rows,
  Map<String, Set<String>> synonyms, {
  int lessonIndex = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [synonymGroupsProvider.overrideWith((ref) async => synonyms)],
      child: MaterialApp(
        home: Scaffold(
          body: ExerciseCompleteTab(rows: rows, lessonIndex: lessonIndex),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _fieldText(WidgetTester tester, int index) {
  return tester
      .widget<TextField>(find.byType(TextField).at(index))
      .controller!
      .text;
}

void _expectFieldResult(int index, IconData icon) {
  expect(
    find.descendant(
      of: find.byType(AnswerField).at(index),
      matching: find.byIcon(icon),
    ),
    findsOneWidget,
  );
}
