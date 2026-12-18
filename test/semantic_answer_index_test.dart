import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/semantic_answer_index.dart';

void main() {
  SemanticAnswerIndex buildIndex() {
    final dictionary = Dictionary.fromJson({
      'v': 1,
      'e': [
        ['hospitalo', 'hospital'],
        ['malsanulejo', 'ambulance (place), hospital, infirmary'],
        ['doktoro', 'doctor (title)'],
        ['Aglo', 'Aquila'],
        ['aglo', 'eagle'],
      ],
    });
    return SemanticAnswerIndex.fromRows(dictionary.rows);
  }

  test('builds English answer variants with parentheticals stripped', () {
    final index = buildIndex();

    expect(index.eoToEnglishAnswerVariants['doktoro'], {
      'doctor title',
      'doctor',
    });
  });

  test('splits multi-sense glosses into English variants', () {
    final index = buildIndex();

    expect(index.eoToEnglishAnswerVariants['hospitalo'], contains('hospital'));
    expect(
      index.eoToEnglishAnswerVariants['malsanulejo'],
      containsAll(['hospital', 'infirmary']),
    );
  });

  test('aggregates duplicate headwords case-insensitively', () {
    final index = buildIndex();

    expect(
      index.eoToEnglishAnswerVariants['aglo'],
      containsAll(['aquila', 'eagle']),
    );
  });

  test('merges curated English variants', () {
    final dictionary = Dictionary.fromJson({
      'v': 1,
      'e': [
        ['oni', 'one, they, people'],
      ],
    });
    final index = SemanticAnswerIndex.fromRows(
      dictionary.rows,
      curatedEnglishVariants: {
        'oni': {'you'},
      },
    );

    expect(index.eoToEnglishAnswerVariants['oni'], containsAll(['one', 'you']));
  });
}
