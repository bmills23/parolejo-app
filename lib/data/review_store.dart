import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/refresh_schedule.dart';
import '../logic/reminder_plan.dart';

/// Review history per lesson and the reminder settings, on the device only.
class ReviewStore {
  static String _key(int lesson) => 'review_$lesson';
  static const _reminderKey = 'reminder_state';

  Future<Map<int, LessonReviewState>> all() async {
    final p = await SharedPreferences.getInstance();
    final result = <int, LessonReviewState>{};
    for (final key in p.getKeys()) {
      if (!key.startsWith('review_')) continue;
      final raw = p.getString(key);
      if (raw == null) continue;
      try {
        final s = LessonReviewState.fromJson(jsonDecode(raw) as Map);
        result[s.lesson] = s;
      } on Object {
        // A corrupt entry is dropped; the lesson starts its schedule over.
      }
    }
    return result;
  }

  Future<void> save(LessonReviewState s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key(s.lesson), jsonEncode(s.toJson()));
  }

  Future<ReminderState> reminder() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_reminderKey);
    if (raw == null) return const ReminderState();
    try {
      return ReminderState.fromJson(jsonDecode(raw) as Map);
    } on Object {
      return const ReminderState();
    }
  }

  Future<void> saveReminder(ReminderState r) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_reminderKey, jsonEncode(r.toJson()));
  }

  /// Gives lessons finished before review tracking existed a staggered done
  /// date, once: a no-op as soon as any review state exists.
  Future<void> migrateLegacy(Map<int, bool> done, DateTime now) async {
    if ((await all()).isNotEmpty) return;
    final legacy = [
      for (final e in done.entries)
        if (e.value) e.key,
    ];
    for (final e in staggerLegacy(legacy, now).entries) {
      await save(LessonReviewState(lesson: e.key, doneAt: e.value));
    }
  }
}
