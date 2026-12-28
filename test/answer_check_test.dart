import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/answer_check.dart';

void main() {
  group('esperantigu', () {
    test('replaces x-system digraphs lowercase', () {
      expect(esperantigu('cx gx jx hx sx ux'), 'ĉ ĝ ĵ ĥ ŝ ŭ');
    });

    test('replaces capitalized x-system digraphs', () {
      expect(esperantigu('Cx Gx Jx Hx Sx Ux'), 'Ĉ Ĝ Ĵ Ĥ Ŝ Ŭ');
    });

    test('replaces all occurrences, not just first', () {
      expect(esperantigu('cxcx'), 'ĉĉ');
    });

    test('leaves non-x-system text unchanged', () {
      expect(esperantigu('amiko'), 'amiko');
    });
  });

  group('normalize', () {
    test(
      'trims, lowercases, esperantigas, strips edge punctuation, and folds spaces',
      () {
        expect(normalize('  (CXAMBRO!)  '), 'ĉambro');
        expect(normalize('mi   estas'), 'mi estas');
      },
    );

    test('keeps internal punctuation and hyphens', () {
      expect(normalize('dekstra-flanko'), 'dekstra-flanko');
      expect(normalize('a,b'), 'a,b');
    });
  });

  group('isCorrect deterministic layer', () {
    test('matches single solution case-insensitively', () {
      expect(isCorrect(' AMiK ', 'amik'), isTrue);
    });

    test('matches x-system input against diacritic solution', () {
      expect(isCorrect('cxambro', 'ĉambro'), isTrue);
    });

    test('matches all-caps x-system input against diacritic solution', () {
      expect(isCorrect('CXAMBRO', 'ĉambro'), isTrue);
      expect(isCorrect('MANGXAS', 'manĝas'), isTrue);
    });

    test('matches one of pipe-separated solutions', () {
      expect(isCorrect('desk', 'work bench | desk | desktop'), isTrue);
    });

    test('matches the whole solvo string even if it contains a pipe', () {
      expect(isCorrect('a | b', 'a | b'), isTrue);
    });

    test('accepts folded internal whitespace', () {
      expect(isCorrect('mi  estas', 'mi estas'), isTrue);
    });

    test('accepts surrounding punctuation', () {
      expect(isCorrect('jes.', 'jes'), isTrue);
      expect(isCorrect('(jes)', 'jes'), isTrue);
      expect(isCorrect('  hospital!  ', 'hospital'), isTrue);
    });

    test('rejects a wrong answer', () {
      expect(isCorrect('xyz', 'amik'), isFalse);
    });

    test('rejects empty input even for an empty solution', () {
      expect(isCorrect('', ''), isFalse);
      expect(isCorrect('   ', ''), isFalse);
    });

    test('matches diacritic input against x-system stored solution', () {
      expect(isCorrect('ĉambro', 'cxambro'), isTrue);
    });

    test('rejects bare ASCII input against diacritic solution', () {
      expect(isCorrect('cambro', 'ĉambro'), isFalse);
    });
  });

  group('English answer leniency', () {
    test('variant helper toggles one leading article', () {
      expect(
        englishAnswerLeniencyVariants('hospital'),
        containsAll(['hospital', 'a hospital', 'an hospital', 'the hospital']),
      );
      expect(
        englishAnswerLeniencyVariants('the hospital'),
        containsAll(['hospital', 'the hospital', 'a hospital']),
      );
    });

    test('variant helper drops leading to only from infinitive glosses', () {
      expect(englishAnswerLeniencyVariants('to foresee'), contains('foresee'));
      expect(
        englishAnswerLeniencyVariants('foresee'),
        isNot(contains('to foresee')),
      );
    });

    test('English answer context accepts articles and infinitive marker', () {
      const context = AnswerCheckContext.englishAnswer();

      expect(isCorrect('the hospital', 'hospital', context: context), isTrue);
      expect(isCorrect('hospital', 'the hospital', context: context), isTrue);
      expect(isCorrect('foresee', 'to foresee', context: context), isTrue);
    });

    test('exact mode does not apply English answer leniency', () {
      expect(isCorrect('the hospital', 'hospital'), isFalse);
      expect(isCorrect('foresee', 'to foresee'), isFalse);
    });
  });

  group('apostrophes', () {
    const english = AnswerCheckContext.englishAnswer();

    test('typed curly apostrophes match a straight one', () {
      for (final mark in ['\u2019', '\u2018', '\u02BC']) {
        expect(
          isCorrect('s${mark}appeler', "s'appeler", context: english),
          isTrue,
        );
        expect(isCorrect('l${mark}amiko', "l'amiko"), isTrue);
      }
    });

    test('a typed straight apostrophe matches a curly one', () {
      expect(
        isCorrect("s'appeler", 's\u2019appeler', context: english),
        isTrue,
      );
      expect(isCorrect("l'amiko", 'l\u2019amiko'), isTrue);
    });

    test('a missing apostrophe is still wrong', () {
      expect(
        isCorrect('sappeler', 's\u2019appeler', context: english),
        isFalse,
      );
    });

    test('curly quotes around an answer are stripped like straight ones', () {
      expect(normalize('\u2018jes\u2019'), 'jes');
      expect(normalizeEnglish('\u2018yes\u2019'), 'yes');
    });
  });

  group('English-answer normalization', () {
    test('does not x-convert English answers', () {
      const ctx = AnswerCheckContext.englishAnswer();
      expect(isCorrect('auxiliary', 'auxiliary', context: ctx), isTrue);
      expect(normalizeEnglish('auxiliary'), 'auxiliary');
    });
    test('still applies article and punctuation leniency', () {
      const ctx = AnswerCheckContext.englishAnswer();
      expect(isCorrect('the hospital', 'hospital', context: ctx), isTrue);
      expect(isCorrect('hospital.', 'hospital', context: ctx), isTrue);
    });
    test('Esperanto answers still get x-system', () {
      expect(normalize('cxambro'), 'ĉambro');
    });
  });
}
