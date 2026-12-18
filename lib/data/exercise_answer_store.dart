import 'package:shared_preferences/shared_preferences.dart';

/// Persists typed exercise answers so they survive navigation and app restart.
class ExerciseAnswerStore {
  String answerKey(int lesson, String exercise, int field) =>
      'ans_${lesson}_${exercise}_$field';

  Future<void> setAnswer(String key, String text) async {
    final p = await SharedPreferences.getInstance();
    if (text.isEmpty) {
      await p.remove(key);
    } else {
      await p.setString(key, text);
    }
  }

  Future<String> answer(String key) async {
    final p = await SharedPreferences.getInstance();
    return p.getString(key) ?? '';
  }
}
