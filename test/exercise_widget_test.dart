import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/answer_check.dart';
import 'package:esperanto12/logic/synonym_index.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

void main() {
  testWidgets('field turns correct on right answer (x-system)', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerField(controller: c, solvo: 'ĉambro'),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'cxambro');
    await tester.pump();
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.check);
  });

  testWidgets('field stays incorrect on wrong answer', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerField(controller: c, solvo: 'ĉambro'),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pump();
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.close);
  });

  testWidgets('revealing via the controller turns it correct', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerField(controller: c, solvo: 'ĉambro'),
        ),
      ),
    );
    c.text = 'ĉambro'; // external reveal
    await tester.pump();
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.check);
  });

  testWidgets('field grows with longer input', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerField(
            controller: c,
            solvo: 'x',
            width: 80,
            maxWidth: 320,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump();
    final shortWidth = tester
        .getSize(find.byKey(const Key('answer-field-box')))
        .width;

    await tester.enterText(find.byType(TextField), List.filled(40, 'a').join());
    await tester.pump();
    final longWidth = tester
        .getSize(find.byKey(const Key('answer-field-box')))
        .width;

    expect(longWidth, greaterThan(shortWidth));
    expect(longWidth, lessThanOrEqualTo(320));
    expect(shortWidth, greaterThanOrEqualTo(80));
  });

  testWidgets('field accepts a semantic answer context when provided', (
    tester,
  ) async {
    final context = AnswerCheckContext.eoContentWord(
      synonyms: parseSynonymGroups('[["hospitalo","malsanulejo"]]'),
    );
    final controller = TextEditingController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerField(
            controller: controller,
            solvo: 'hospitalo',
            context: context,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'malsanulejo');
    await tester.pump();

    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.check);
  });
}
