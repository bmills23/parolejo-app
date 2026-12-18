import 'package:esperanto12/logic/dictionary.dart';
import 'package:test/test.dart';

import '../tool/lib/audit.dart';

void main() {
  group('extractLessonTokens', () {
    test('collects distinct Esperanto surface forms from lesson content', () {
      final tokens = extractLessonTokens([
        {
          'title': [
            {'type': 'word', 'text': 'Saluton'},
            {'type': 'punct', 'text': '!'},
          ],
          'paragraphs': [
            [
              {'type': 'word', 'text': 'Marko'},
              {'type': 'punct', 'text': '.'},
              {'type': 'word', 'text': 'marko'},
            ],
          ],
          'exercises': {
            'translate': [
              {'prompt': 'Ĉu vi vidas?'},
            ],
            'complete': [
              {
                'segments': [
                  {'kind': 'text', 'text': 'Ili lernant'},
                  {'kind': 'blank', 'solvo': 'oj'},
                  {'kind': 'text', 'text': '.'},
                ],
              },
              {
                'segments': [
                  {'kind': 'text', 'text': 'La'},
                  {'kind': 'blank', 'solvo': 'ĉambro'},
                  {'kind': 'text', 'text': 'estas granda.'},
                ],
              },
              {
                'segments': [
                  {'kind': 'text', 'text': 'bonaj famili'},
                  {'kind': 'blank', 'solvo': 'an'},
                  {'kind': 'text', 'text': 'oj'},
                ],
              },
            ],
            'translateAnswer': [
              {
                'demando': 'Who is here?',
                'parts': [
                  {'kind': 'blank', 'solvo': 'Kiu'},
                  {'kind': 'blank', 'solvo': 'estas'},
                  {'kind': 'punct', 'text': '?'},
                ],
              },
            ],
          },
        },
      ]);

      expect(tokens, [
        'Saluton',
        'Marko',
        'Ĉu',
        'vi',
        'vidas',
        'Ili',
        'lernantoj',
        'La',
        'ĉambro',
        'estas',
        'granda',
        'bonaj',
        'familianoj',
        'Kiu',
      ]);
      expect(tokens, isNot(contains('Who')));
      expect(tokens, isNot(contains('oj')));
      expect(tokens, isNot(contains('Laĉambro')));
    });
  });

  group('resolveToken', () {
    final dictionary = Dictionary.fromJson({
      'v': 1,
      'e': [
        ['hundo', 'dog'],
        ['paroli', 'to speak'],
        ['ĉevalo', 'horse'],
      ],
    });

    test('resolves exact vocab before lowercase vocab', () {
      final result = resolveToken('Vera', {
        'Vera': ['Vera'],
        'vera': ['true'],
      }, dictionary);

      expect(result.resolved, isTrue);
      expect(result.source, 'vocab:exact');
      expect(result.headword, 'Vera');
    });

    test('resolves lowercase vocab', () {
      final result = resolveToken('Hundo', {
        'hundo': ['dog'],
      }, dictionary);

      expect(result.resolved, isTrue);
      expect(result.source, 'vocab:lowercase');
      expect(result.headword, 'hundo');
    });

    test('resolves candidate vocab after morphology normalization', () {
      final result = resolveToken('Parolas', {
        'parol': ['to speak'],
      }, dictionary);

      expect(result.resolved, isTrue);
      expect(result.source, 'vocab:candidate');
      expect(result.headword, 'parol');
    });

    test(
      'resolves candidate dictionary entries with x-system normalization',
      () {
        final result = resolveToken('cxevalon', {}, dictionary);

        expect(result.resolved, isTrue);
        expect(result.source, 'dict:candidate');
        expect(result.headword, 'ĉevalo');
      },
    );

    test('reports unresolved misses', () {
      final result = resolveToken('zzzz', {}, dictionary);

      expect(result.resolved, isFalse);
      expect(result.source, 'unresolved');
      expect(result.headword, isNull);
    });
  });
}
