import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/ui/tabs/exercise_translate_tab.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Solvu fills + greens all fields, Forigu clears them', (
    tester,
  ) async {
    final items = [
      TranslateItem('amikino', 'friend | female friend'),
      TranslateItem('tablo', 'table'),
    ];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ExerciseTranslateTab(items: items, lessonIndex: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // initially all wrong (red close icons)
    expect(find.byIcon(Icons.close), findsNWidgets(2));

    await tester.tap(find.text('Solvu'));
    await tester.pumpAndSettle();
    // both revealed -> green checks, no red
    expect(find.byIcon(Icons.check), findsNWidgets(2));
    expect(find.text('friend'), findsOneWidget); // first solution filled

    await tester.tap(find.text('Forigu'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close), findsNWidgets(2));
  });
}
