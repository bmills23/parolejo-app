/// When to send the one refresh reminder. Pure: the caller supplies the clock
/// and does the scheduling.
library;

import 'refresh_schedule.dart';

/// Reminder settings plus what the app remembers about past reminders.
class ReminderState {
  final bool enabled;

  /// Local time of day for reminders, in minutes after midnight.
  final int minutesOfDay;

  /// Reminders in a row that passed with no refresh after them.
  final int ignoredCount;

  /// When the pending reminder is set to go off; null when none is pending.
  final DateTime? lastScheduledAt;

  /// When the last ignored reminder went off.
  final DateTime? lastIgnoredAt;
  final bool permissionAsked;

  const ReminderState({
    this.enabled = false,
    this.minutesOfDay = 19 * 60,
    this.ignoredCount = 0,
    this.lastScheduledAt,
    this.lastIgnoredAt,
    this.permissionAsked = false,
  });

  ReminderState copyWith({
    bool? enabled,
    int? minutesOfDay,
    int? ignoredCount,
    DateTime? lastScheduledAt,
    bool clearLastScheduledAt = false,
    DateTime? lastIgnoredAt,
    bool? permissionAsked,
  }) => ReminderState(
    enabled: enabled ?? this.enabled,
    minutesOfDay: minutesOfDay ?? this.minutesOfDay,
    ignoredCount: ignoredCount ?? this.ignoredCount,
    lastScheduledAt: clearLastScheduledAt
        ? null
        : lastScheduledAt ?? this.lastScheduledAt,
    lastIgnoredAt: lastIgnoredAt ?? this.lastIgnoredAt,
    permissionAsked: permissionAsked ?? this.permissionAsked,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'minutesOfDay': minutesOfDay,
    'ignoredCount': ignoredCount,
    if (lastScheduledAt != null)
      'lastScheduledAt': lastScheduledAt!.toIso8601String(),
    if (lastIgnoredAt != null)
      'lastIgnoredAt': lastIgnoredAt!.toIso8601String(),
    'permissionAsked': permissionAsked,
  };

  factory ReminderState.fromJson(Map json) {
    DateTime? date(String key) {
      final v = json[key];
      return v is String ? DateTime.tryParse(v) : null;
    }

    return ReminderState(
      enabled: (json['enabled'] as bool?) ?? false,
      minutesOfDay: (json['minutesOfDay'] as int?) ?? 19 * 60,
      ignoredCount: (json['ignoredCount'] as int?) ?? 0,
      lastScheduledAt: date('lastScheduledAt'),
      lastIgnoredAt: date('lastIgnoredAt'),
      permissionAsked: (json['permissionAsked'] as bool?) ?? false,
    );
  }
}

class ReminderPlan {
  /// When to send the reminder; null for none.
  final DateTime? at;
  final int? lesson;

  /// The state to save, with [at] recorded as the pending reminder.
  final ReminderState state;
  const ReminderPlan({this.at, this.lesson, required this.state});

  bool get stopped => state.ignoredCount >= 2;
}

DateTime _slot(DateTime day, int minutes) =>
    DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);

ReminderPlan planReminder({
  required ReminderState state,
  required Iterable<LessonReviewState> lessons,
  required DateTime now,
}) {
  final refreshes = [
    for (final l in lessons)
      if (l.lastRefreshAt != null) l.lastRefreshAt!,
  ];
  bool refreshedSince(DateTime t) => refreshes.any((r) => !r.isBefore(t));

  var s = state;
  // Any refresh after the last ignored reminder wipes the slate.
  if (s.ignoredCount > 0 &&
      s.lastIgnoredAt != null &&
      refreshedSince(s.lastIgnoredAt!)) {
    s = s.copyWith(ignoredCount: 0);
  }
  // A pending reminder whose time has passed was either answered or ignored.
  final pending = s.lastScheduledAt;
  if (pending != null && !pending.isAfter(now)) {
    s = refreshedSince(pending)
        ? s.copyWith(ignoredCount: 0, clearLastScheduledAt: true)
        : s.copyWith(
            ignoredCount: s.ignoredCount + 1,
            lastIgnoredAt: pending,
            clearLastScheduledAt: true,
          );
  }

  ReminderPlan none() =>
      ReminderPlan(state: s.copyWith(clearLastScheduledAt: true));

  if (!s.enabled || s.ignoredCount >= 2) return none();

  int? lesson;
  DateTime? due;
  for (final l in lessons) {
    final d = dueDay(l);
    if (d == null) continue;
    if (due == null || d.isBefore(due) || (d == due && l.lesson < lesson!)) {
      due = d;
      lesson = l.lesson;
    }
  }
  if (due == null) return none();

  final today = DateTime(now.year, now.month, now.day);
  var at = _slot(due.isAfter(today) ? due : today, s.minutesOfDay);
  if (!at.isAfter(now)) {
    at = _slot(DateTime(at.year, at.month, at.day + 1), s.minutesOfDay);
  }
  final ignoredAt = s.lastIgnoredAt;
  if (s.ignoredCount == 1 && ignoredAt != null) {
    final floor = _slot(
      DateTime(ignoredAt.year, ignoredAt.month, ignoredAt.day + 2),
      s.minutesOfDay,
    );
    if (at.isBefore(floor)) at = floor;
  }
  return ReminderPlan(
    at: at,
    lesson: lesson,
    state: s.copyWith(lastScheduledAt: at),
  );
}
