import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/ui/tabs/exercise_translate_answer_tab.dart';

import 'support/roboto.dart';

const _article = 'определенный артикль';
const _long = 'viac (2. stupeň prídavného mena a príslovky)';

void main() {
  setUpAll(loadRoboto);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, double scale) async {
    await tester.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ExerciseTranslateAnswerTab(
              lessonIndex: 1,
              rows: [
                TranslateAnswerRow('Где комната?', [
                  TranslateAnswerPart(
                    kind: 'blank',
                    label: _article,
                    solvo: 'la',
                  ),
                  TranslateAnswerPart(
                    kind: 'blank',
                    label: _long,
                    solvo: 'pli',
                  ),
                  TranslateAnswerPart(kind: 'punct', text: '?'),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('long prompts show in full at 360 px, text scale $scale', (
      tester,
    ) async {
      await pump(tester, scale);

      expect(tester.takeException(), isNull);
      for (final prompt in [_article, _long]) {
        final text = find.text(prompt);
        expect(text, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.overflow, isNot(TextOverflow.ellipsis));
        expect(tester.getTopRight(text).dx, lessThanOrEqualTo(360));
      }
      // The prompt sits above its own field.
      expect(
        tester.getBottomLeft(find.text(_article)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(TextField).first).dy),
      );
    });
  }

  testWidgets('a screen reader gets the prompt once, as the field name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, 1);

    final named = find.semantics.byLabel(RegExp(RegExp.escape(_article)));
    expect(named, findsOneWidget);
    expect(
      named.evaluate().single.getSemanticsData().flagsCollection.isTextField,
      isTrue,
    );
    handle.dispose();
  });
}
