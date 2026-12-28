import 'package:test/test.dart';

import '../tool/lib/profanity.dart';

void main() {
  group('scanEntries', () {
    test('flags strong English profanity in glosses as whole words', () {
      final flags = scanEntries([(headword: 'malbeni', gloss: 'to say fuck')]);

      expect(flags, hasLength(1));
      expect(flags.single.headword, 'malbeni');
      expect(flags.single.reason, startsWith('english:'));
    });

    test('does not flag clean glosses or word-boundary near misses', () {
      final flags = scanEntries([
        (headword: 'klaso', gloss: 'class'),
        (headword: 'koro', gloss: 'heart'),
      ]);

      expect(flags, isEmpty);
    });

    test('flags Esperanto vulgar root prefixes', () {
      final flags = scanEntries([(headword: 'fiki', gloss: 'to copulate')]);

      expect(flags, hasLength(1));
      expect(flags.single.reason, 'esperanto-root:fik');
    });
  });

  test('exerciseEntries reads all three exercises of a lesson', () {
    final entries = exerciseEntries([
      {
        'exercises': {
          'translate': [
            {'prompt': 'hundaĉo', 'solvo': 'cur'},
          ],
          'complete': [
            {
              'segments': [
                {'kind': 'text', 'text': 'Mi est'},
                {'kind': 'blank', 'solvo': 'as'},
              ],
              'translation': 'I am',
            },
          ],
          'translateAnswer': [
            {
              'demando': 'Who is here?',
              'parts': [
                {'kind': 'blank', 'label': 'who', 'solvo': 'Kiu'},
              ],
            },
          ],
        },
      },
    ]);

    expect(entries, [
      (headword: 'hundaĉo', gloss: 'cur'),
      (headword: 'Mi estas', gloss: 'I am'),
      (headword: 'Kiu', gloss: 'Who is here?; who'),
    ]);
  });
}
