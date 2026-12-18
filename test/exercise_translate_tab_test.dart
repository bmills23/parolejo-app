import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/semantic_answer_index.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/tabs/exercise_translate_tab.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('accepts ESPDIC English variants from the Esperanto prompt', (
    tester,
  ) async {
    final index = _index([
      ['antaŭĉambro', 'anteroom, antechamber'],
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          semanticAnswerIndexProvider.overrideWith((ref) async => index),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ExerciseTranslateTab(
              lessonIndex: 1,
              items: [TranslateItem('antaŭĉambro', 'front room')],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'the antechamber');
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(AnswerField),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
  });
}

SemanticAnswerIndex _index(List<List<String>> rows) {
  final dictionary = Dictionary.fromJson({'v': 1, 'e': rows});
  return SemanticAnswerIndex.fromRows(dictionary.rows);
}
