import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/settings_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('isDark defaults false when unset', () async {
    final store = SettingsStore();

    expect(await store.isDark(), isFalse);
  });

  test('setDark true round-trips', () async {
    final store = SettingsStore();

    await store.setDark(true);

    expect(await store.isDark(), isTrue);
  });

  test('setDark persists in SharedPreferences', () async {
    final store = SettingsStore();

    await store.setDark(true);
    final prefs = await SharedPreferences.getInstance();

    expect(prefs.getBool('dark'), isTrue);
  });

  test('courseLang defaults en when unset', () async {
    final store = SettingsStore();

    expect(await store.courseLang(), 'en');
  });

  test('setCourseLang round-trips', () async {
    final store = SettingsStore();

    await store.setCourseLang('es');

    expect(await store.courseLang(), 'es');
  });

  test(
    'hasCourseLang is false when unset and true after setCourseLang',
    () async {
      final store = SettingsStore();

      expect(await store.hasCourseLang(), isFalse);

      await store.setCourseLang('de');

      expect(await store.hasCourseLang(), isTrue);
    },
  );

  test('courseLang returns arbitrary saved codes as-is', () async {
    final store = SettingsStore();

    await store.setCourseLang('zz');

    expect(await store.courseLang(), 'zz');
  });

  test('playbackSpeed defaults to 1.0 when unset', () async {
    final store = SettingsStore();

    expect(await store.playbackSpeed(), 1.0);
  });

  test(
    'setPlaybackSpeed round-trips and persists under playback_speed',
    () async {
      final store = SettingsStore();

      await store.setPlaybackSpeed(0.5);
      final prefs = await SharedPreferences.getInstance();

      expect(await store.playbackSpeed(), 0.5);
      expect(prefs.getDouble('playback_speed'), 0.5);
    },
  );

  test('textScale defaults to 1.0 when unset', () async {
    final store = SettingsStore();

    expect(await store.textScale(), 1.0);
  });

  test('setTextScale round-trips and persists under text_scale', () async {
    final store = SettingsStore();

    await store.setTextScale(1.3);
    final prefs = await SharedPreferences.getInstance();

    expect(await store.textScale(), 1.3);
    expect(prefs.getDouble('text_scale'), 1.3);
  });

  test('lessonPosition defaults to 0 when unset', () async {
    final store = SettingsStore();

    expect(await store.lessonPosition(3), 0);
  });

  test(
    'setLessonPosition round-trips per lesson under lesson_pos_<n>',
    () async {
      final store = SettingsStore();

      await store.setLessonPosition(3, 42);
      final prefs = await SharedPreferences.getInstance();

      expect(await store.lessonPosition(3), 42);
      expect(prefs.getInt('lesson_pos_3'), 42);
      // A different lesson keeps its own (still unset) position.
      expect(await store.lessonPosition(4), 0);
    },
  );

  test(
    'setLessonPosition with seconds <= 0 removes the saved position',
    () async {
      final store = SettingsStore();

      await store.setLessonPosition(3, 42);
      await store.setLessonPosition(3, 0);
      final prefs = await SharedPreferences.getInstance();

      expect(prefs.containsKey('lesson_pos_3'), isFalse);
      expect(await store.lessonPosition(3), 0);
    },
  );
}
