import 'package:esperanto12/logic/morphology.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('candidateLemmas', () {
    test('strips accusative from correlatives', () {
      expect(candidateLemmas('kiun'), ['kiun', 'kiu', 'ki']);
    });

    test('strips plural after accusative', () {
      expect(candidateLemmas('hundojn'), [
        'hundojn',
        'hundoj',
        'hundo',
        'hund',
      ]);
    });

    test('strips verb endings', () {
      expect(candidateLemmas('lernis'), ['lernis', 'lern']);
    });

    test('keeps plural form before singular and bare root', () {
      expect(candidateLemmas('amikoj'), ['amikoj', 'amiko', 'amik']);
    });
  });

  group('candidateHeadwords', () {
    test('adds verb dictionary citation forms for stripped roots', () {
      expect(candidateHeadwords('lernis'), [
        'lernis',
        'lern',
        'lerni',
        'lerno',
        'lerna',
        'lerne',
      ]);
    });

    test('recovers infinitives from present-tense verbs', () {
      expect(candidateHeadwords('parolas'), contains('paroli'));
    });

    test('keeps noun citation forms from accusative plural nouns', () {
      expect(candidateHeadwords('hundojn'), contains('hundo'));
    });
  });
}
