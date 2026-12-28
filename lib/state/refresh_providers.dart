import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/review_store.dart';
import '../logic/refresh_picker.dart';
import '../logic/refresh_schedule.dart';
import '../logic/reminder_plan.dart';
import '../models/refresh_question.dart';
import '../notifications/reminder_scheduler.dart';
import 'providers.dart';

final reviewStoreProvider = Provider((ref) => ReviewStore());

/// Overridden in main() with the real scheduler.
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => NoopReminderScheduler(),
);

/// The random source for picking refresh content, seedable in tests.
final refreshRandomProvider = Provider<Random>((ref) => Random());

/// The clock, overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Whether questions a fluent reviewer has not approved are shown. Release
/// builds show only approved ones.
final showUnreviewedProvider = Provider<bool>((ref) => !kReleaseMode);

/// Developer-only tools (the test reminder). Never shown in release builds.
final showDevToolsProvider = Provider<bool>((ref) => !kReleaseMode);

final refreshQuestionsSourceProvider = FutureProvider<String>(
  (ref) => rootBundle.loadString('assets/content/refresh_questions.json'),
);

final refreshQuestionsProvider =
    FutureProvider<Map<int, List<RefreshQuestion>>>((ref) async {
      final all = parseRefreshQuestions(
        await ref.watch(refreshQuestionsSourceProvider.future),
      );
      if (ref.watch(showUnreviewedProvider)) return all;
      return {
        for (final e in all.entries)
          e.key: [
            for (final q in e.value)
              if (q.reviewed) q,
          ],
      };
    });

final reviewStatesProvider = FutureProvider<Map<int, LessonReviewState>>(
  (ref) => ref.read(reviewStoreProvider).all(),
);

final dueLessonsProvider = FutureProvider<List<int>>((ref) async {
  final states = await ref.watch(reviewStatesProvider.future);
  return dueLessons(states.values, ref.read(clockProvider)());
});

final reminderStateProvider = FutureProvider<ReminderState>(
  (ref) => ref.read(reviewStoreProvider).reminder(),
);

/// Whether the phone lets the app notify. Read again on every reschedule, so
/// also when the app resumes.
final notificationsAllowedProvider = FutureProvider<bool>(
  (ref) => ref.read(reminderSchedulerProvider).notificationsAllowed(),
);

/// Shown wherever reminders cannot work because the phone blocks them.
const remindersBlockedMessage =
    'Reminders blocked. Allow them in phone settings.';

/// Changes that touch lesson progress, the review schedule and reminders.
class RefreshController {
  RefreshController(this.ref);
  final Ref ref;

  ReviewStore get _store => ref.read(reviewStoreProvider);

  /// [askReminders] explains reminders and returns whether the learner wants
  /// them; it is called the first time any lesson is marked done.
  Future<void> setLessonDone(
    int lesson,
    bool done, {
    Future<bool> Function()? askReminders,
  }) async {
    await ref.read(progressStoreProvider).markLessonDone(lesson, done);
    final now = ref.read(clockProvider)();
    await _store.save(done ? markDone(lesson, now) : markNotDone(lesson));
    ref.invalidate(lessonDoneProvider(lesson));
    ref.invalidate(lessonDoneMapProvider);
    ref.invalidate(reviewStatesProvider);
    ref.invalidate(dueLessonsProvider);
    if (done && askReminders != null) await _offerReminders(askReminders);
    await reschedule();
  }

  /// Called after a refresh is saved. [askReminders] offers reminders to a
  /// learner never asked (someone who finished lessons before 0.7.0).
  Future<void> afterRefresh({Future<bool> Function()? askReminders}) async {
    if (askReminders != null) await _offerReminders(askReminders);
    // The reminder this answers may still be showing; scheduling the next one
    // would leave it there.
    await ref.read(reminderSchedulerProvider).cancel();
    await reschedule();
  }

  /// Asks once: the explainer, then the system prompt if wanted.
  Future<void> _offerReminders(Future<bool> Function() askReminders) async {
    if ((await _store.reminder()).permissionAsked) return;
    final wanted = await askReminders();
    final granted =
        wanted && await ref.read(reminderSchedulerProvider).requestPermission();
    // Read again: a reschedule may have saved while the dialogs were open.
    final r = await _store.reminder();
    await _store.saveReminder(
      r.copyWith(permissionAsked: true, enabled: granted),
    );
  }

  /// Turns reminders back on after they paused for being ignored; false when
  /// the system refused permission.
  Future<bool> resumeReminders() => setRemindersEnabled(true);

  /// Turns reminders on or off; false when the system refused permission.
  Future<bool> setRemindersEnabled(bool on) async {
    final granted =
        on && await ref.read(reminderSchedulerProvider).requestPermission();
    final r = await _store.reminder();
    await _store.saveReminder(
      r.copyWith(enabled: granted, ignoredCount: 0, permissionAsked: true),
    );
    await reschedule();
    return granted || !on;
  }

  Future<void> setReminderTime(int minutesOfDay) async {
    final r = await _store.reminder();
    await _store.saveReminder(
      r.copyWith(
        minutesOfDay: minutesOfDay,
        // The new time replaces a reminder that is running late.
        clearLastScheduledAt: r.inGrace(ref.read(clockProvider)()),
      ),
    );
    await reschedule();
  }

  /// Development builds only: a reminder for the earliest finished lesson in
  /// one minute, to check delivery and taps without waiting a day. False when
  /// no lesson is done. The next reschedule (on resume) replaces it.
  Future<bool> sendTestReminder() async {
    final done = [
      for (final s in (await _store.all()).values)
        if (s.doneAt != null) s.lesson,
    ]..sort();
    if (done.isEmpty) return false;
    final n = done.first;
    final lesson = await ref.read(lessonProvider(n).future);
    await ref
        .read(reminderSchedulerProvider)
        .schedule(
          at: ref.read(clockProvider)().add(const Duration(minutes: 1)),
          lesson: n,
          title: 'Refresh · $n. ${lesson.titleText}',
          body: reminderLine(lesson),
          picture: await _picture(n),
        );
    return true;
  }

  /// Replaces the pending reminder with the one the schedule calls for now.
  /// While the phone blocks notifications there is none, and one that could not
  /// be shown was not ignored.
  Future<void> reschedule() async {
    final scheduler = ref.read(reminderSchedulerProvider);
    final allowed = await scheduler.notificationsAllowed();
    final now = ref.read(clockProvider)();
    final state = await _store.reminder();
    // Nothing runs when the hour of grace ends, so a reminder already shown
    // must be followed up now or not at all.
    final delivered = state.inGrace(now) && !await scheduler.isPending();
    final plan = allowed
        ? planReminder(
            state: state,
            lessons: (await _store.all()).values,
            now: now,
            delivered: delivered,
          )
        : ReminderPlan(state: state.copyWith(clearLastScheduledAt: true));
    await _store.saveReminder(plan.state);
    ref.invalidate(notificationsAllowedProvider);
    // A new day may have made lessons due since these were read.
    ref.invalidate(reminderStateProvider);
    ref.invalidate(reviewStatesProvider);
    ref.invalidate(dueLessonsProvider);
    final at = plan.at, n = plan.lesson;
    if (at == null || n == null) {
      await scheduler.cancel();
      return;
    }
    // Its time has come and it may still arrive: replacing it would lose it.
    if (!at.isAfter(now)) return;
    // Scheduling with the same id replaces the pending reminder.
    final lesson = await ref.read(lessonProvider(n).future);
    await scheduler.schedule(
      at: at,
      lesson: n,
      title: 'Refresh · $n. ${lesson.titleText}',
      body: reminderLine(lesson),
      picture: await _picture(n),
    );
  }

  /// The lesson illustration (WebP bytes); null if it cannot be loaded.
  Future<Uint8List?> _picture(int lesson) async {
    try {
      final nn = lesson.toString().padLeft(2, '0');
      final data = await rootBundle.load('assets/img/$nn.webp');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } on Object {
      return null;
    }
  }
}

final refreshControllerProvider = Provider((ref) => RefreshController(ref));
