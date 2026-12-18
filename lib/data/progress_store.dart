import 'package:shared_preferences/shared_preferences.dart';

/// Per-lesson progress + lightweight continuity state (last lesson opened,
/// last tab viewed), backed by SharedPreferences.
class ProgressStore {
  Future<void> markLessonDone(int index, bool done) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('lesson_done_$index', done);
  }

  Future<bool> isLessonDone(int index) async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('lesson_done_$index') ?? false;
  }

  Future<void> setLastLesson(int index) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('last_lesson', index);
  }

  Future<int?> lastLesson() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('last_lesson');
  }

  Future<void> setLessonTab(int lesson, int tab) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('lesson_tab_$lesson', tab);
  }

  Future<int> lessonTab(int lesson) async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('lesson_tab_$lesson') ?? 0;
  }
}
