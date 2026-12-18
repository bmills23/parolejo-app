import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/gloss.dart';

void main() {
  group('splitTopLevelGloss', () {
    test('splits comma and semicolon only outside parentheses', () {
      expect(splitTopLevelGloss('to aim (at, for), mean (to say); target'), [
        'to aim (at, for)',
        'mean (to say)',
        'target',
      ]);
    });

    test('filters empty senses after trimming', () {
      expect(splitTopLevelGloss(' hospital, , infirmary; '), [
        'hospital',
        'infirmary',
      ]);
    });
  });

  group('strictGlossSenses', () {
    test('keeps parenthetical qualifiers as strict sense text', () {
      expect(strictGlossSenses('doctor (title)'), {'doctor title'});
    });

    test('normalizes case and whitespace', () {
      expect(strictGlossSenses('  Hospital  ; sick   room '), {
        'hospital',
        'sick room',
      });
    });
  });

  group('englishAnswerGlossVariants', () {
    test('adds parenthetical-stripped variants for English answers', () {
      expect(englishAnswerGlossVariants('doctor (title)'), {
        'doctor title',
        'doctor',
      });
    });

    test(
      'keeps phrase-level variants without splitting words inside phrases',
      () {
        expect(englishAnswerGlossVariants('right-hand, sick person'), {
          'right-hand',
          'sick person',
        });
      },
    );
  });
}
