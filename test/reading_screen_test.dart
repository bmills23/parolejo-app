import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/models/reading_text.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/reading_screen.dart';

ReadingText fixture() => ReadingText.fromJson({
  'id': 'ci-b1-test',
  'title': 'Provo',
  'level': 'B1',
  'series': '',
  'characterThread': '',
  'source': {
    'originalTitle': 'T',
    'author': 'A',
    'translator': null,
    'sourceUrl': 'https://e.org',
    'license': 'public-domain',
    'publicDomainBasis': 'died 1875',
    'adaptationNote': 'retelling',
  },
  'titleTokens': [],
  'paragraphs': [
    [
      {
        'type': 'word',
        'text': 'hundo',
        'morphemes': ['hund', 'o'],
      },
      {'type': 'punct', 'text': '.'},
    ],
  ],
  'audioAssetRef': null,
  'grammarNote': '',
});

void main() {
  Widget harness(List<Override> overrides) => ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      home: ReadingScreen(
        reading: fixture(),
        lookup: (k) => k == 'hundo' ? ['dog'] : null,
      ),
    ),
  );

  testWidgets('renders paragraphs and a word tap shows the gloss', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness([
        dictionaryProvider.overrideWith(
          (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('hundo'), findsOneWidget);
    await tester.tap(find.text('hundo'));
    await tester.pumpAndSettle();
    expect(find.text('dog'), findsOneWidget);
  });

  testWidgets('no audio asset does not throw', (tester) async {
    await tester.pumpWidget(
      harness([
        dictionaryProvider.overrideWith(
          (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('reading text honors the textScaleProvider', (tester) async {
    await tester.pumpWidget(
      harness([
        dictionaryProvider.overrideWith(
          (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
        ),
        textScaleProvider.overrideWith((ref) => 1.5),
      ]),
    );
    await tester.pumpAndSettle();

    final word = find.text('hundo');
    expect(word, findsOneWidget);
    expect(MediaQuery.textScalerOf(tester.element(word)).scale(10), 15.0);
  });
}
