import 'package:test/test.dart';

import '../tool/lib/yaml_to_json.dart';

void main() {
  group('applyVocabOverrides', () {
    test('fix replaces translations and preserves POS', () {
      final original = {
        'amik': {
          't': ['friend'],
          'pos': 'radiko',
        },
      };

      final result = applyVocabOverrides(original, {
        'fix': {
          'amik': ['friend', 'pal'],
        },
        'add': {},
        'suppress': [],
      });

      expect(result['amik'], {
        't': ['friend', 'pal'],
        'pos': 'radiko',
      });
      expect(original['amik'], {
        't': ['friend'],
        'pos': 'radiko',
      });
    });

    test('add inserts override POS entries', () {
      final result = applyVocabOverrides(
        {
          'amik': {
            't': ['friend'],
            'pos': 'radiko',
          },
        },
        {
          'fix': {},
          'add': {'nova': 'new'},
          'suppress': [],
        },
      );

      expect(result['nova'], {
        't': ['new'],
        'pos': 'override',
      });
    });

    test('suppress removes exact and case-insensitive matches', () {
      final result = applyVocabOverrides(
        {
          'Marko': {
            't': ['Marko'],
            'pos': 'nomo',
          },
          'amik': {
            't': ['friend'],
            'pos': 'radiko',
          },
        },
        {
          'fix': {},
          'add': {},
          'suppress': ['marko'],
        },
      );

      expect(result, isNot(contains('Marko')));
      expect(result, contains('amik'));
    });

    test('empty overrides return equal content without mutating input', () {
      final original = {
        'amik': {
          't': ['friend'],
          'pos': 'radiko',
        },
      };

      final result = applyVocabOverrides(original, {
        'fix': {},
        'add': {},
        'suppress': [],
      });

      expect(result, original);
      expect(identical(result, original), isFalse);
    });
  });
}
