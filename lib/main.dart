import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'age/age_check.dart';
import 'app.dart';
import 'app_version.dart';
import 'audio/asset_cache.dart';
import 'audio/lesson_audio_handler.dart';
import 'data/exercise_answer_store.dart';
import 'data/progress_store.dart';
import 'data/review_store.dart';
import 'data/settings_store.dart';
import 'notifications/reminder_scheduler.dart';
import 'state/providers.dart';
import 'state/refresh_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = SettingsStore();
  final dark = await settings.isDark();
  final courseLang = await settings.courseLang();
  final langChosen = await settings.hasCourseLang();
  final playbackSpeed = await settings.playbackSpeed();
  final textScale = await settings.textScale();
  final lastSeenVersion = await settings.lastSeenVersion();
  // Lessons finished before 0.7.0 have no done date; give them one, staggered.
  final progress = ProgressStore();
  await ReviewStore().migrateLegacy({
    for (var i = 1; i <= 12; i++) i: await progress.isLessonDone(i),
  }, DateTime.now());
  // Before the learner can change the course language.
  await ExerciseAnswerStore().migrateTranslateAnswers(courseLang);
  await refreshAudioCache(
    version: appVersion,
    cachedBy: settings.audioCacheVersion,
    setCachedBy: settings.setAudioCacheVersion,
  );
  final reminders = LocalReminderScheduler();
  await reminders.init();
  final audioHandler = await AudioService.init(
    builder: () => LessonAudioHandler(onPosition: settings.setLessonPosition),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.bryanmills.parolejo.audio',
      androidNotificationChannelName: 'Lesson audio',
      // Keep the notification while paused (so the user can resume), and keep
      // it dismissible. ongoing:true would require stopForegroundOnPause:true.
      androidStopForegroundOnPause: false,
    ),
  );
  runApp(
    ProviderScope(
      overrides: [
        darkModeProvider.overrideWith((ref) => dark),
        courseLangProvider.overrideWith((ref) => courseLang),
        langChosenProvider.overrideWith((ref) => langChosen),
        audioHandlerProvider.overrideWithValue(audioHandler),
        playbackSpeedProvider.overrideWith((ref) => playbackSpeed),
        textScaleProvider.overrideWith((ref) => textScale),
        lastSeenVersionProvider.overrideWith((ref) => lastSeenVersion),
        reminderSchedulerProvider.overrideWithValue(reminders),
      ],
      child: const App(),
    ),
  );
  AgeCheck().start();
}
