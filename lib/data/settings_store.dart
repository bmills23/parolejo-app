import 'package:shared_preferences/shared_preferences.dart';

class SettingsStore {
  Future<void> setDark(bool dark) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark', dark);
  }

  Future<bool> isDark() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('dark') ?? false;
  }

  Future<void> setCourseLang(String code) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('course_lang', code);
  }

  Future<String> courseLang() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('course_lang') ?? 'en';
  }

  Future<bool> hasCourseLang() async {
    final p = await SharedPreferences.getInstance();
    return p.containsKey('course_lang');
  }

  /// Remembered lesson-audio playback speed (1.0 = normal). Reapplied to new
  /// lessons so a chosen slow speed sticks.
  Future<void> setPlaybackSpeed(double speed) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('playback_speed', speed);
  }

  Future<double> playbackSpeed() async {
    final p = await SharedPreferences.getInstance();
    return p.getDouble('playback_speed') ?? 1.0;
  }

  /// Text scale for lesson and reading text (1.0 = default).
  Future<void> setTextScale(double scale) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('text_scale', scale);
  }

  Future<double> textScale() async {
    final p = await SharedPreferences.getInstance();
    return p.getDouble('text_scale') ?? 1.0;
  }

  /// Last audio position (seconds) for a lesson, so playback resumes where the
  /// user left off. 0 means start from the beginning.
  Future<void> setLessonPosition(int lesson, int seconds) async {
    final p = await SharedPreferences.getInstance();
    if (seconds <= 0) {
      await p.remove('lesson_pos_$lesson');
    } else {
      await p.setInt('lesson_pos_$lesson', seconds);
    }
  }

  Future<int> lessonPosition(int lesson) async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('lesson_pos_$lesson') ?? 0;
  }

  /// The app version whose "What's new" the user last saw. Null on installs
  /// from before 0.6.0, which did not record it.
  Future<String?> lastSeenVersion() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('last_seen_version');
  }

  Future<void> setLastSeenVersion(String version) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('last_seen_version', version);
  }

  /// The app version that made the audio copies in the cache; null when that
  /// was not recorded (before 0.7.0).
  Future<String?> audioCacheVersion() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('audio_cache_version');
  }

  Future<void> setAudioCacheVersion(String version) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('audio_cache_version', version);
  }
}
