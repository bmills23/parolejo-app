import 'package:shared_preferences/shared_preferences.dart';

/// Persists typed exercise answers so they survive navigation and app restart.
class ExerciseAnswerStore {
  /// Translate answers are in the course language, so their key carries [lang].
  /// The other exercises are answered in Esperanto, the same in every course,
  /// and keep one key for all languages.
  String answerKey(int lesson, String exercise, int field, {String? lang}) =>
      exercise == 'translate' && lang != null
      ? 'ans_${lang}_${lesson}_${exercise}_$field'
      : 'ans_${lesson}_${exercise}_$field';

  static final _oldTranslateKey = RegExp(r'^ans_(\d+)_translate_(\d+)$');

  /// Moves the Translate answers saved before keys had a language (0.6.0) to
  /// [lang]. Nothing records which language they were typed in, so this runs at
  /// the start of the app with the language in use when it was last closed,
  /// before the learner can pick another. An answer already saved for [lang]
  /// is left alone, and so is the old one.
  Future<void> migrateTranslateAnswers(String lang) async {
    final p = await SharedPreferences.getInstance();
    for (final key in p.getKeys().toList()) {
      final m = _oldTranslateKey.firstMatch(key);
      if (m == null) continue;
      final to = answerKey(
        int.parse(m[1]!),
        'translate',
        int.parse(m[2]!),
        lang: lang,
      );
      if (!p.containsKey(to)) await moveAnswer(key, to);
    }
  }

  /// Moves the text saved under [from] to [to].
  Future<void> moveAnswer(String from, String to) async {
    final p = await SharedPreferences.getInstance();
    final text = p.getString(from);
    if (text == null) return;
    await p.setString(to, text);
    await p.remove(from);
  }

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
