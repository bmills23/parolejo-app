import 'package:test/test.dart';

import '../tool/lib/espdic_to_json.dart';

void main() {
  group('applyDictionaryOverrides', () {
    test('fix replaces gloss and preserves headword position', () {
      final result = applyDictionaryOverrides(
        [
          (headword: 'amiko', gloss: 'friend'),
          (headword: 'hundo', gloss: 'dog'),
        ],
        {
          'fix': {'amiko': 'friend, pal'},
          'add': {},
          'suppress': [],
        },
      );

      expect(result, [
        (headword: 'amiko', gloss: 'friend, pal'),
        (headword: 'hundo', gloss: 'dog'),
      ]);
    });

    test('add inserts new entries', () {
      final result = applyDictionaryOverrides(
        [(headword: 'hundo', gloss: 'dog')],
        {
          'fix': {},
          'add': {'kato': 'cat'},
          'suppress': [],
        },
      );

      expect(result, [
        (headword: 'hundo', gloss: 'dog'),
        (headword: 'kato', gloss: 'cat'),
      ]);
    });

    test('suppress removes exact and case-insensitive matches', () {
      final result = applyDictionaryOverrides(
        [(headword: 'Marko', gloss: 'Mark'), (headword: 'hundo', gloss: 'dog')],
        {
          'fix': {},
          'add': {},
          'suppress': ['marko'],
        },
      );

      expect(result, [(headword: 'hundo', gloss: 'dog')]);
    });

    test('accepts dictionary JSON rows as input', () {
      final result = applyDictionaryOverrides(
        [
          ['hundo', 'dog'],
        ],
        {
          'fix': {'hundo': 'hound'},
          'add': {},
          'suppress': [],
        },
      );

      expect(result, [(headword: 'hundo', gloss: 'hound')]);
    });

    test('empty overrides return equal content', () {
      final entries = [
        (headword: 'amiko', gloss: 'friend'),
        (headword: 'hundo', gloss: 'dog'),
      ];

      final result = applyDictionaryOverrides(entries, {
        'fix': {},
        'add': {},
        'suppress': [],
      });

      expect(result, entries);
      expect(identical(result, entries), isFalse);
    });
  });
}
