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
