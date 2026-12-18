import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/ui/settings_screen.dart';

void main() {
  test('resetAllData clears all shared preferences keys', () async {
    SharedPreferences.setMockInitialValues({
      'dark': true,
      'course_lang': 'es',
      'lesson_done_1': true,
      'answer_l1_translate_0': 'x',
    });

    await resetAllData();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getKeys(), isEmpty);
  });
}
