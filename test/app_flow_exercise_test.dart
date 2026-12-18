import 'package:esperanto12/ui/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets('lesson answer exercise grades x-system input and reveals', (
    tester,
  ) async {
    await pumpAppFlow(tester);

    await tester.tap(find.textContaining('Start · 1.').first);
    await tester.pumpAndSettle();

    expect(find.byType(LessonScreen), findsOneWidget);
    expect(find.text('1. Amiko Marko'), findsOneWidget);

    await tester.tap(find.text('Answer'));
    await tester.pumpAndSettle();

    expect(
      find.text('Is your friend Ana writing in the room now?'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).at(4), 'Cxu');
    await tester.pump();
    expectAnswerFieldIcon(4, Icons.check);

    await tester.tap(find.text('Solvu'));
    await tester.pumpAndSettle();

    expect(textFieldValue(tester, 4), 'Ĉu');
    expect(textFieldValue(tester, 5), 'via');
    expectAnswerFieldIcon(4, Icons.check);
    expectAnswerFieldIcon(5, Icons.check);
  });
}
