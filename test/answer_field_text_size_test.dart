import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

import 'support/roboto.dart';

void main() {
  setUpAll(loadRoboto);

  for (final scale in [1.0, 1.5, 2.0]) {
    for (final answer in ['malsanulejo', 'mi']) {
      testWidgets('"$answer" is fully visible at text scale $scale', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(360, 800),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: Wrap(
                  children: [
                    AnswerField(
                      controller: controller,
                      solvo: answer,
                      width: 80,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.enterText(find.byType(TextField), answer);
        await tester.pumpAndSettle();

        final editable = tester
            .state<EditableTextState>(find.byType(EditableText))
            .renderEditable;
        expect(
          editable.size.width,
          greaterThanOrEqualTo(editable.getMaxIntrinsicWidth(double.infinity)),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
