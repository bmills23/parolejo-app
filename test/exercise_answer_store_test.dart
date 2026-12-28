import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/exercise_answer_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('answerKey matches the persisted keys used by exercise tabs', () {
    final store = ExerciseAnswerStore();

    expect(store.answerKey(1, 'translate', 0), 'ans_1_translate_0');
    expect(store.answerKey(2, 'complete', 3), 'ans_2_complete_3');
    expect(
      store.answerKey(12, 'translateAnswer', 7),
      'ans_12_translateAnswer_7',
    );
  });

  test('only Translate keys carry the course language', () {
    final store = ExerciseAnswerStore();

    expect(
      store.answerKey(1, 'translate', 0, lang: 'de'),
      'ans_de_1_translate_0',
    );
    expect(store.answerKey(2, 'complete', 3, lang: 'de'), 'ans_2_complete_3');
    expect(
      store.answerKey(12, 'translateAnswer', 7, lang: 'de'),
      'ans_12_translateAnswer_7',
    );
  });

  test('moveAnswer copies the text to the new key and drops the old', () async {
    SharedPreferences.setMockInitialValues({'ans_1_translate_0': 'friend'});
    final store = ExerciseAnswerStore();

    await store.moveAnswer('ans_1_translate_0', 'ans_en_1_translate_0');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ans_en_1_translate_0'), 'friend');
    expect(prefs.containsKey('ans_1_translate_0'), isFalse);
  });

  test('setAnswer and answer round-trip text', () async {
    final store = ExerciseAnswerStore();
    final key = store.answerKey(1, 'translate', 0);

    await store.setAnswer(key, 'friend');

    expect(await store.answer(key), 'friend');
  });

  test('setAnswer with empty text removes the persisted key', () async {
    final store = ExerciseAnswerStore();
    final key = store.answerKey(1, 'translate', 0);

    await store.setAnswer(key, 'friend');
    await store.setAnswer(key, '');

    final prefs = await SharedPreferences.getInstance();
    expect(await store.answer(key), '');
    expect(prefs.containsKey(key), isFalse);
  });
}
