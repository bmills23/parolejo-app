import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../tool/lib/yaml_to_json.dart';

void main() {
  group('text tokenization', () {
    test('parseWord turns morpheme list into structured word', () {
      expect(parseWord(['lern', 'ant', 'o']), {
        'type': 'word',
        'morphemes': ['lern', 'ant', 'o'],
        'text': 'lernanto',
      });
    });
    test('parseWord keeps punctuation string as punct', () {
      expect(parseWord('.'), {'type': 'punct', 'text': '.'});
    });
    test('parseParagraph maps a list of words', () {
      final p = parseParagraph([
        ['Marko'],
        '.',
      ]);
      expect(p, [
        {
          'type': 'word',
          'morphemes': ['Marko'],
          'text': 'Marko',
        },
        {'type': 'punct', 'text': '.'},
      ]);
    });
  });

  group('exercises', () {
    test('parseTranslate (Ex1) -> word + solutions', () {
      final r = parseTranslate([
        {
          'amikino': ['friend', 'female friend'],
        },
        {'hotelĉambro': 'hotel room'},
      ]);
      expect(r, [
        {'prompt': 'amikino', 'solvo': 'friend | female friend'},
        {'prompt': 'hotelĉambro', 'solvo': 'hotel room'},
      ]);
    });

    test('applyExerciseOverrides replaces one answer and keeps the order', () {
      final rows = [
        {'prompt': 'a', 'solvo': '1'},
        {'prompt': 'b', 'solvo': '2'},
      ];
      expect(applyExerciseOverrides(rows, {'b': '3'}), [
        {'prompt': 'a', 'solvo': '1'},
        {'prompt': 'b', 'solvo': '3'},
      ]);
      expect(applyExerciseOverrides(rows, null), rows);
      // A correction whose row has gone upstream must not vanish unseen.
      expect(
        () => applyExerciseOverrides(rows, {'c': '3'}),
        throwsArgumentError,
      );
    });

    test('parseComplete (Ex2) -> visible segments + blanks', () {
      final r = parseComplete([
        [
          {'videbla': 'mi vojaĝ'},
          {'solvo': 'ad'},
          {'videbla': 'us'},
        ],
      ]);
      expect(r, [
        {
          'segments': [
            {'kind': 'text', 'text': 'mi vojaĝ'},
            {'kind': 'blank', 'solvo': 'ad'},
            {'kind': 'text', 'text': 'us'},
          ],
        },
      ]);
    });

    test(
      'completeSentence spells a row the way upstream keys translations',
      () {
        expect(
          completeSentence([
            {'videbla': 'Marko estas en la'},
            {'videbla': null},
            {'solvo': 'ĉambro'},
            {'videbla': '.'},
          ]),
          'Marko estas en la ĉambro.',
        );
        expect(
          completeSentence([
            {'videbla': 'Marko kaj Aleksandro estas lernant'},
            {'solvo': 'oj'},
            {'videbla': null},
            {'videbla': 'kaj sportist'},
            {'solvo': 'oj'},
            {'videbla': '.'},
          ]),
          'Marko kaj Aleksandro estas lernantoj kaj sportistoj.',
        );
      },
    );

    test('parseComplete attaches each row\'s translation when given', () {
      final rows = [
        [
          {'videbla': 'Li'},
          {'videbla': null},
          {'solvo': 'sidas'},
          {'videbla': '.'},
        ],
      ];
      expect(
        parseComplete(
          rows,
          translations: [
            {'Li sidas.': 'He sits.'},
          ],
        ).single['translation'],
        'He sits.',
      );
      expect(parseComplete(rows).single.containsKey('translation'), isFalse);
      expect(
        () => parseComplete(
          rows,
          translations: [
            {'Ŝi sidas.': 'She sits.'},
          ],
        ),
        throwsStateError,
      );
    });

    test('parseTranslateAnswer (Ex3) -> question + guided pairs', () {
      final r = parseTranslateAnswer([
        {
          'demando': 'Who is your friend?',
          'rektatraduko': [
            {'Kiu': 'Who'},
            {'estas': 'is'},
            '?',
          ],
        },
      ]);
      expect(r, [
        {
          'demando': 'Who is your friend?',
          'parts': [
            {'kind': 'blank', 'label': 'Who', 'solvo': 'Kiu'},
            {'kind': 'blank', 'label': 'is', 'solvo': 'estas'},
            {'kind': 'punct', 'text': '?'},
          ],
        },
      ]);
    });
  });

  test('translatorCredit splits the named people from AI makers', () {
    expect(
      translatorCredit('de', 'Deutsch', {
        'aŭtoroj': [
          {'nomo': 'Georg Jähnig', 'github': 'georgjaehnig'},
          {'nomo': 'Sebastian Hartwig', 'github': null},
          {'nomo': 'OpenAI', 'github': 'openai'},
        ],
      }),
      {
        'code': 'de',
        'native': 'Deutsch',
        'people': ['Georg Jähnig', 'Sebastian Hartwig'],
        'ai': ['OpenAI'],
      },
    );
    expect(translatorCredit('xx', 'X', {}), {
      'code': 'xx',
      'native': 'X',
      'people': <String>[],
      'ai': <String>[],
    });
  });

  test('a language translated by an AI model is flagged', () {
    expect(
      isAiTranslated({
        'aŭtoroj': [
          {'nomo': 'OpenAI', 'github': 'openai'},
        ],
      }),
      isTrue,
    );
    expect(
      isAiTranslated({
        'aŭtoroj': [
          {'nomo': 'Leo de Cooman', 'github': 'GrizaLeono'},
        ],
      }),
      isFalse,
    );
    expect(isAiTranslated({'stato': 'preta'}), isFalse);
  });

  group('vocab + ui merge', () {
    test('mergeVocab records translations + POS category per word', () {
      final r = mergeVocab([
        (category: 'radiko', data: {'amikino': 'girl-friend'}),
        (
          category: 'radiko',
          data: {
            'loĝ': ['to live', 'to reside'],
          },
        ),
      ]);
      expect(r['amikino']!['t'], ['girl-friend']);
      expect(r['amikino']!['pos'], 'radiko');
      expect(r['loĝ']!['t'], ['to live', 'to reside']);
    });

    test('mergeVocab: novaj never overrides an existing real POS', () {
      final r = mergeVocab([
        (category: 'radiko', data: {'amik': 'friend'}),
        (category: 'novaj', data: {'amik': 'friend (new)'}),
      ]);
      expect(r['amik']!['pos'], 'radiko');
      expect(r['amik']!['t'], ['friend']);
    });

    test('mergeUi merges fasado maps keyed by Esperanto string', () {
      final r = mergeUi([
        {'Teksto': 'Text'},
        {'Solvu': 'Solve', 'Forigu': 'Reset'},
      ]);
      expect(r['Teksto'], 'Text');
      expect(r['Forigu'], 'Reset');
    });
  });

  group('appendices', () {
    test('orderedTable shapes a simple eo->en map to a list of pairs', () {
      final r = orderedTable({'unu': 'one', 'du': 'two'});
      expect(r, [
        {'eo': 'unu', 'en': 'one'},
        {'eo': 'du', 'en': 'two'},
      ]);
    });
    test('orderedTable joins list-valued translations', () {
      final r = orderedTable({
        'al': ['to', 'toward'],
      });
      expect(r, [
        {'eo': 'al', 'en': 'to, toward'},
      ]);
    });
    test('orderedList shapes a bare eo list to eo-only pairs', () {
      final r = orderedList(['unu', 'du']);
      expect(r, [
        {'eo': 'unu', 'en': ''},
        {'eo': 'du', 'en': ''},
      ]);
    });
  });

  group('golden (requires generated assets)', () {
    test('lesson 01 is morpheme-tokenized and has all 3 exercise buckets', () {
      final f = File('assets/content/lessons/01.json');
      if (!f.existsSync() || f.readAsStringSync().trim() == '{}') {
        // Converter not run yet; skip until Task 6 generates real content.
        return;
      }
      final json = jsonDecode(f.readAsStringSync());
      final firstWord = (json['paragraphs'][0][0]) as Map;
      expect(firstWord['text'], 'Marko');
      expect(json['exercises']['translate'], isNotEmpty);
      expect(json['exercises']['complete'], isNotEmpty);
      expect(json['exercises']['translateAnswer'], isNotEmpty);
    });
  });
}
