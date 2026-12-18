import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/search_index.dart';

Lesson _lesson(int i, List<String> words) => Lesson.fromJson({
  'index': i,
  'titleText': 'L$i',
  'grammar': '',
  'title': [],
  'paragraphs': [
    [
      for (final w in words)
        {
          'type': 'word',
          'morphemes': [w],
          'text': w,
        },
    ],
  ],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

void main() {
  final vocab = {
    'amiko': ['friend'],
    'kafejo': ['cafe'],
    'tablo': ['table'],
  };
  final index = buildSearchIndex([
    _lesson(1, ['amiko']),
    _lesson(2, ['kafejo', 'amiko']),
  ], vocab);

  test('a lesson word carries the lessons it appears in', () {
    final amiko = index.firstWhere((e) => e.eo == 'amiko');
    expect(amiko.lessons, [1, 2]);
  });

  test('vocab-only words have no lessons but remain course entries', () {
    final tablo = index.firstWhere((e) => e.eo == 'tablo');
    expect(tablo.lessons, isEmpty);
    expect(tablo.source, 'course');
  });

  test('search matches Esperanto and English', () {
    expect(searchEntries(index, 'kafej').map((e) => e.eo), contains('kafejo'));
    expect(searchEntries(index, 'friend').map((e) => e.eo), contains('amiko'));
    expect(searchEntries(index, ''), isEmpty);
  });

  test('x-system query matches diacritic words', () {
    final results = searchEntries([
      SearchEntry('ĉevalo', ['horse'], [1]),
    ], 'cx');

    expect(results.map((e) => e.eo), ['ĉevalo']);
  });

  test('h-system query matches diacritic words as an alternative', () {
    final results = searchEntries([
      SearchEntry('ĉevalo', ['horse'], [1]),
    ], 'ch');

    expect(results.map((e) => e.eo), ['ĉevalo']);
  });

  test('diacritic query remains supported unchanged', () {
    final results = searchEntries([
      SearchEntry('ĉevalo', ['horse'], [1]),
    ], 'ĉ');

    expect(results.map((e) => e.eo), ['ĉevalo']);
  });

  test('root matches rank above substring-only Esperanto hits', () {
    final results = searchEntries([
      SearchEntry('mallerni', ['to unlearn'], [1]),
      SearchEntry('lernejo', ['school'], [1]),
      SearchEntry('lernanto', ['student'], [1]),
    ], 'lern');

    expect(results.map((e) => e.eo).take(2), ['lernejo', 'lernanto']);
    expect(results.map((e) => e.eo).last, 'mallerni');
  });

  test('exact Esperanto hits rank before prefix hits', () {
    final results = searchEntries([
      SearchEntry('amikino', ['female friend'], [1]),
      SearchEntry('amiko', ['friend'], [1]),
    ], 'amiko');

    expect(results.map((e) => e.eo), ['amiko', 'amikino']);
  });

  test('translation hits rank below Esperanto hits', () {
    final results = searchEntries([
      SearchEntry('hundo', ['amiko'], [1]),
      SearchEntry('amiko', ['friend'], [1]),
    ], 'amiko');

    expect(results.map((e) => e.eo), ['amiko', 'hundo']);
  });

  test('direction filters restrict which side can match', () {
    final entries = [
      SearchEntry('hundo', ['dog'], [1]),
      SearchEntry('doge', ['doge'], [2]),
      SearchEntry('virhundo', ['male dog'], [3]),
    ];

    expect(
      searchEntries(
        entries,
        'dog',
        direction: SearchDirection.enToEo,
      ).map((e) => e.eo),
      ['hundo', 'virhundo'],
    );
    expect(
      searchEntries(
        entries,
        'dog',
        direction: SearchDirection.eoToEn,
      ).map((e) => e.eo),
      ['doge'],
    );
    expect(searchEntries(entries, 'dog').map((e) => e.eo), [
      'doge',
      'hundo',
      'virhundo',
    ]);
    expect(
      searchEntries(
        entries,
        'ale',
        direction: SearchDirection.enToEo,
      ).map((e) => e.eo),
      ['virhundo'],
    );
  });

  test('course entries rank above dictionary entries in the same tier', () {
    final results = searchEntries([
      SearchEntry('pomo', ['apple'], const <int>[], source: 'dict'),
      SearchEntry('pomo', ['apple'], [1]),
    ], 'pomo');

    expect(results.map((e) => e.source), ['course', 'dict']);
  });

  test('limit is respected', () {
    final results = searchEntries(
      [
        SearchEntry('amiko', ['friend'], [1]),
        SearchEntry('arbo', ['tree'], [1]),
        SearchEntry('akvo', ['water'], [1]),
      ],
      'a',
      limit: 2,
    );

    expect(results, hasLength(2));
  });

  test('buildDictionaryEntries converts ESPDIC rows', () {
    final dictionary = Dictionary.fromJson({
      'v': 1,
      'e': [
        ['hundo', 'dog'],
      ],
    });

    final entries = buildDictionaryEntries(dictionary);

    expect(entries, hasLength(1));
    expect(entries.single.eo, 'hundo');
    expect(entries.single.translations, ['dog']);
    expect(entries.single.lessons, isEmpty);
    expect(entries.single.source, 'dict');
  });
}
