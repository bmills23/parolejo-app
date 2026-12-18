import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/progress_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('lesson done round-trip', () async {
    final s = ProgressStore();
    expect(await s.isLessonDone(3), isFalse);
    await s.markLessonDone(3, true);
    expect(await s.isLessonDone(3), isTrue);
  });

  test('last lesson round-trip (null default)', () async {
    final s = ProgressStore();
    expect(await s.lastLesson(), isNull);
    await s.setLastLesson(5);
    expect(await s.lastLesson(), 5);
  });

  test('lesson tab round-trip (default 0)', () async {
    final s = ProgressStore();
    expect(await s.lessonTab(2), 0);
    await s.setLessonTab(2, 4);
    expect(await s.lessonTab(2), 4);
  });
}
