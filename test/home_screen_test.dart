import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/ui/home_screen.dart';

Future<void> pumpHome(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(600, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    const ProviderScope(child: MaterialApp(home: HomeScreen())),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    rootBundle.clear();
  });

  testWidgets('fresh install: Start card targets lesson 1, 0/12 shown', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(find.textContaining('Start'), findsOneWidget);
    expect(find.text('0/12'), findsOneWidget);
  });

  testWidgets(
    'mid-course: Continue targets first unfinished, not last opened',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'lesson_done_1': true,
        'lesson_done_2': true,
        'last_lesson': 1, // user backtracked to review lesson 1
      });
      await pumpHome(tester);
      expect(find.textContaining('Continue'), findsOneWidget);
      expect(find.textContaining('3.'), findsWidgets); // lesson 3 is next
      expect(find.text('2/12'), findsOneWidget);
    },
  );

  testWidgets('all done: completion card shown', (tester) async {
    SharedPreferences.setMockInitialValues({
      for (var i = 1; i <= 12; i++) 'lesson_done_$i': true,
    });
    await pumpHome(tester);
    expect(find.textContaining('Course complete'), findsOneWidget);
    expect(find.text('12/12'), findsOneWidget);
  });

  testWidgets('old nav tiles are gone from Course tab', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(find.text('Vocabulary'), findsNothing);
    expect(find.text('Search'), findsNothing);
    expect(find.text('Flashcards'), findsNothing);
    expect(find.text('Appendices'), findsNothing);
  });

  testWidgets('Reading library section remains', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpHome(tester);
    expect(find.text('Reading library (beta)'), findsOneWidget);
  });
}
