import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/answer_check.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/semantic_answer_index.dart';

void main() {
  test('parseAnswerEquivalences reads eo headword to english variants', () {
    final parsed = parseAnswerEquivalences('{"oni": ["you"], "Oni": ["YOU"]}');
    expect(parsed['oni'], {'you'});
  });

  test('parseAnswerEquivalences returns empty map for corrupt JSON', () {
    expect(parseAnswerEquivalences('{ not json'), isEmpty);
  });

  test('parseAnswerEquivalences returns empty map for non-map JSON', () {
    expect(parseAnswerEquivalences('[]'), isEmpty);
  });

  test('parseAnswerEquivalences skips non-list values', () {
    expect(parseAnswerEquivalences('{"oni":"you"}'), isEmpty);
  });

  test('parseAnswerEquivalences skips blank headwords', () {
    expect(parseAnswerEquivalences('{" ":["x"]}'), isEmpty);
  });

  test('parseAnswerEquivalences normalizes mixed list values', () {
    expect(parseAnswerEquivalences('{"oni":["", 1, " YOU "]}'), {
      'oni': {'1', 'you'},
    });
  });

  test('curated variants merge into English answer variants', () {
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

    expect(index.eoToEnglishAnswerVariants['oni'], contains('you'));
    expect(index.eoToEnglishAnswerVariants['oni'], contains('one'));

    final english = AnswerCheckContext.englishAnswer(
      answerIndex: index,
      promptHeadword: 'oni',
    );
    expect(isCorrect('you', 'one | they | people', context: english), isTrue);
    expect(isCorrect('one', 'one | they | people', context: english), isTrue);
  });

  test('curated variants never apply to Esperanto-answer mode', () {
    // Esperanto-answer grading uses curated synonym groups, never the English
    // curated variants. With no synonym group for oni/vi, neither is accepted.
    const eo = AnswerCheckContext.eoContentWord(
      synonyms: <String, Set<String>>{},
    );
    expect(isCorrect('oni', 'vi', context: eo), isFalse);
    expect(isCorrect('vi', 'oni', context: eo), isFalse);
  });
}
