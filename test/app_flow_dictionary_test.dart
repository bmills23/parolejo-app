import 'package:esperanto12/ui/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets('course dictionary result opens its lesson', (tester) async {
    await pumpAppFlow(tester);

    await tapBottomNav(tester, 'Dictionary');
    // 'Dictionary' appears in both the nav bar and the screen title, so assert
    // the search field (unique to the dictionary screen) is shown instead.
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'amiko');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    final result = find.widgetWithText(ListTile, 'amiko');
    expect(result, findsOneWidget);

    await tester.tap(result);
    await tester.pumpAndSettle();

    expect(find.byType(LessonScreen), findsOneWidget);
    expect(find.text('1. Amiko Marko'), findsOneWidget);
    expect(find.text('Text'), findsOneWidget);
  });
}
