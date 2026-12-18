import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/models/exercise.dart';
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
}
