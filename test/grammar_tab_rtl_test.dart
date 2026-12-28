import 'dart:convert';
import 'dart:io';

import 'package:esperanto12/ui/tabs/grammar_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _leftToRightIsolate = '\u2066';

/// The right-to-left course languages wrap Esperanto examples in
/// `<bdi dir="ltr">` on the course website. The converter turns those into
/// Unicode isolates (see tool/lib/inline_html.dart); this checks that every
/// lesson's grammar renders as text, with the emphasis around and inside each
/// isolate applied rather than left behind as literal markers.
void main() {
  for (final lang in ['ar', 'he', 'fa']) {
    testWidgets('$lang grammar renders without raw tags or stray markers', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 20000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final problems = <String>[];
      var isolatedParagraphs = 0;
      for (var i = 1; i <= 12; i++) {
        final nn = i.toString().padLeft(2, '0');
        final lesson =
            jsonDecode(
                  File(
                    'assets/content/lang/$lang/lessons/$nn.json',
                  ).readAsStringSync(),
                )
                as Map;

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(nn),
            home: Scaffold(
              body: GrammarTab(markdown: lesson['grammar'] as String),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rendered = tester
            .widgetList<RichText>(find.byType(RichText))
            .map((rich) => rich.text.toPlainText());
        for (final text in rendered) {
          final isolated = text.contains(_leftToRightIsolate);
          if (isolated) isolatedParagraphs++;
          if (text.contains('<') ||
              text.contains('>') ||
              (isolated && text.contains('*'))) {
            problems.add('lesson $nn: $text');
          }
        }
      }

      expect(isolatedParagraphs, greaterThan(100));
      expect(problems, isEmpty);
    });
  }
}
