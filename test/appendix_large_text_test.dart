import 'dart:convert';
import 'dart:io';

import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/appendices_screen.dart';
import 'package:esperanto12/ui/widgets/table_words_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The appendices on a 360 px phone, with long glosses and larger text.
void main() {
  setUp(rootBundle.clear);

  Map<String, dynamic> appendices(String lang) =>
      jsonDecode(
            File(
              'assets/content/lang/$lang/appendices.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    required String lang,
    double scale = 1,
    // Tall, so that every row is built.
    double height = 20000,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(360, height);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          courseLangProvider.overrideWith((ref) => lang),
          appendicesProvider.overrideWith((ref) async => appendices(lang)),
        ],
        child: MaterialApp(
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: home,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Every line of [text] has room: none is cut off or drawn over a neighbour.
  void expectWhole(WidgetTester tester, String text) {
    final finder = find.text(text);
    expect(finder, findsWidgets, reason: text);
    for (final paragraph in tester.renderObjectList<RenderParagraph>(
      find.descendant(of: finder, matching: find.byType(RichText)),
    )) {
      expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      expect(
        paragraph.size.height,
        greaterThanOrEqualTo(
          paragraph.getMaxIntrinsicHeight(paragraph.size.width) - 0.5,
        ),
        reason: text,
      );
    }
  }

  for (final (lang, scale) in [('uk', 1.0), ('uk', 2.0), ('en', 2.0)]) {
    for (final (key, tab) in [
      ('pronouns', 'Pronouns'),
      ('prepositions', 'Prepositions'),
      ('suffixes', 'Suffixes'),
    ]) {
      testWidgets('$lang $key are whole at $scale', (tester) async {
        await pump(tester, const AppendicesScreen(), lang: lang, scale: scale);
        final target = find.widgetWithText(Tab, tab);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        for (final row in appendices(lang)[key] as List) {
          expectWhole(tester, (row as Map)['eo'] as String);
          expectWhole(tester, row['en'] as String);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  // Greek and Indonesian have the longest row labels.
  for (final lang in ['en', 'uk', 'el', 'id']) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$lang correlatives fit at $scale', (tester) async {
        final data = (appendices(lang)['tableWords'] as Map)
            .cast<String, dynamic>();
        await pump(
          tester,
          Scaffold(body: TableWordsGrid(data: data)),
          lang: lang,
          scale: scale,
          height: 5000,
        );
        expect(tester.takeException(), isNull);
        final tables = find.byType(DataTable);
        expect(
          tester.getSize(tables.first).width,
          lessThanOrEqualTo(0.4 * 360 + 0.5),
        );
        // The frozen column and the scrolling part keep the same rows.
        expect(
          tester.getSize(tables.first).height,
          tester.getSize(tables.last).height,
        );
        for (final row in (data['rows'] as List).cast<Map>()) {
          expectWhole(tester, row['meaning'] as String);
        }
      });
    }
  }
}
