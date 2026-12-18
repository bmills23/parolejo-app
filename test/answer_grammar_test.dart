import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/answer_grammar.dart';

void main() {
  group('grammarSignature', () {
    test('detects noun plural and accusative flags', () {
      expect(
        grammarSignature('hospitalon'),
        const GrammarSignature(
          wordClass: 'noun',
          plural: false,
          accusative: true,
        ),
      );
      expect(
        grammarSignature('hospitalojn'),
        const GrammarSignature(
          wordClass: 'noun',
          plural: true,
          accusative: true,
        ),
      );
    });

    test('detects adjective and adverb classes', () {
      expect(
        grammarSignature('belaj'),
        const GrammarSignature(
          wordClass: 'adjective',
          plural: true,
          accusative: false,
        ),
      );
      expect(
        grammarSignature('rapide'),
        const GrammarSignature(
          wordClass: 'adverb',
          plural: false,
          accusative: false,
        ),
      );
    });

    test('detects verb ending classes', () {
      expect(
        grammarSignature('parolas'),
        const GrammarSignature(wordClass: 'verb', verbEnding: 'as'),
      );
      expect(
        grammarSignature('parolis'),
        const GrammarSignature(wordClass: 'verb', verbEnding: 'is'),
      );
      expect(grammarSignature('parolas'), isNot(grammarSignature('parolis')));
    });

    test('detects all verb ending classes as distinct', () {
      const words = [
        'parolas',
        'parolis',
        'parolos',
        'parolus',
        'paroli',
        'parolu',
      ];
      final signatures = {
        for (final word in words) word: grammarSignature(word),
      };

      for (final word in words) {
        expect(signatures[word], isNotNull, reason: word);
      }
      expect(signatures.values.toSet(), hasLength(words.length));
      expect(signatures['parolos']!.verbEnding, 'os');
      expect(signatures['parolus']!.verbEnding, 'us');
      expect(signatures['paroli']!.verbEnding, 'i');
      expect(signatures['parolu']!.verbEnding, 'u');
    });

    test('rejects multi-word and ambiguous short words', () {
      expect(grammarSignature('bona tago'), isNull);
      expect(grammarSignature('mi'), isNull);
    });
  });

  group('citationPosForHeadword', () {
    test('returns citation POS from ESPDIC headword endings', () {
      expect(citationPosForHeadword('hospitalo'), 'noun');
      expect(citationPosForHeadword('sana'), 'adjective');
      expect(citationPosForHeadword('rapide'), 'adverb');
      expect(citationPosForHeadword('paroli'), 'verb');
    });
  });

  group('stoplist and content-word eligibility', () {
    test('rejects function words and standalone affixes', () {
      for (final word in ['la', 'ĉu', 'en', 'kaj', 'vi', 'ajn', 'mal', 'ej']) {
        expect(isFunctionWordOrAffix(word), isTrue, reason: word);
        expect(isEligibleContentWord(word), isFalse, reason: word);
      }
    });

    test('rejects correlatives as content words', () {
      for (final word in ['kio', 'kiu', 'tio', 'tiu', 'kia']) {
        expect(isFunctionWordOrAffix(word), isTrue, reason: word);
        expect(isEligibleContentWord(word), isFalse, reason: word);
      }
    });

    test('accepts single content words with grammar signatures', () {
      expect(isEligibleContentWord('hospitalo'), isTrue);
      expect(isEligibleContentWord('malsanulejon'), isTrue);
      expect(isEligibleContentWord('parolas'), isTrue);
    });
  });
}
