import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/exercise_answer_store.dart';
import 'package:esperanto12/logic/synonym_index.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/tabs/exercise_translate_answer_tab.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('blank fields skip punctuation and keep solution order', (
    tester,
  ) async {
    await _pumpTranslateAnswerTab(tester, _translateAnswerRows());

    expect(find.text(','), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('!'), findsOneWidget);

    final answerFields = find.byType(AnswerField);
    expect(answerFields, findsNWidgets(3));
    expect(tester.widget<AnswerField>(answerFields.at(0)).solvo, 'mi');
    expect(tester.widget<AnswerField>(answerFields.at(1)).solvo, 'estas');
    expect(tester.widget<AnswerField>(answerFields.at(2)).solvo, 'ĉambro');

    await tester.enterText(find.byType(TextField).at(0), 'mi');
    await tester.pump();
    _expectFieldResult(0, Icons.check);
    _expectFieldResult(1, Icons.close);
    _expectFieldResult(2, Icons.close);

    await tester.enterText(find.byType(TextField).at(1), 'mi');
    await tester.pump();
    _expectFieldResult(1, Icons.close);

    await tester.enterText(find.byType(TextField).at(1), 'estas');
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
      await _pumpTranslateAnswerTab(tester, _translateAnswerRows());

      await tester.tap(find.text('Solvu'));
      await tester.pumpAndSettle();
      expect(_fieldText(tester, 0), 'mi');
      expect(_fieldText(tester, 1), 'estas');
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
      store.answerKey(6, 'translateAnswer', 2): 'ĉambro',
    });

    await _pumpTranslateAnswerTab(
      tester,
      _translateAnswerRows(),
      lessonIndex: 6,
    );
    expect(_fieldText(tester, 2), 'ĉambro');
    _expectFieldResult(2, Icons.check);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _pumpTranslateAnswerTab(
      tester,
      _translateAnswerRows(),
      lessonIndex: 6,
    );
    expect(_fieldText(tester, 2), 'ĉambro');
    _expectFieldResult(2, Icons.check);
  });

  testWidgets(
    'semantic matching applies only to Esperanto content-word answer blanks',
    (tester) async {
      final synonyms = parseSynonymGroups('[["hospitalo","malsanulejo"]]');

      await _pumpTranslateAnswerTabWithSynonyms(tester, [
        TranslateAnswerRow('Where is the hospital?', [
          TranslateAnswerPart(kind: 'blank', label: 'the', solvo: 'la'),
          TranslateAnswerPart(
            kind: 'blank',
            label: 'hospital',
            solvo: 'hospitalo',
          ),
        ]),
      ], synonyms);

      await tester.enterText(find.byType(TextField).at(0), 'malsanulejo');
      await tester.pump();
      _expectFieldResult(0, Icons.close);

      await tester.enterText(find.byType(TextField).at(1), 'malsanulejo');
      await tester.pump();
      _expectFieldResult(1, Icons.check);
    },
  );
}

List<TranslateAnswerRow> _translateAnswerRows() => [
  TranslateAnswerRow('Who are you?', [
    TranslateAnswerPart(kind: 'blank', label: 'I', solvo: 'mi'),
    TranslateAnswerPart(kind: 'punct', text: ','),
    TranslateAnswerPart(kind: 'blank', label: 'am', solvo: 'estas'),
    TranslateAnswerPart(kind: 'punct', text: '?'),
  ]),
  TranslateAnswerRow('Where is it?', [
    TranslateAnswerPart(kind: 'punct', text: '!'),
    TranslateAnswerPart(kind: 'blank', label: 'room', solvo: 'ĉambro'),
  ]),
];

Future<void> _pumpTranslateAnswerTab(
  WidgetTester tester,
  List<TranslateAnswerRow> rows, {
  int lessonIndex = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: ExerciseTranslateAnswerTab(
            rows: rows,
            lessonIndex: lessonIndex,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpTranslateAnswerTabWithSynonyms(
  WidgetTester tester,
  List<TranslateAnswerRow> rows,
  Map<String, Set<String>> synonyms, {
  int lessonIndex = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [synonymGroupsProvider.overrideWith((ref) async => synonyms)],
      child: MaterialApp(
        home: Scaffold(
          body: ExerciseTranslateAnswerTab(
            rows: rows,
            lessonIndex: lessonIndex,
          ),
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
