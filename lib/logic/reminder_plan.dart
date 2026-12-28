/// When to send the one refresh reminder. Pure: the caller supplies the clock
/// and does the scheduling.
library;

import 'refresh_schedule.dart';

/// How long after its time a reminder may still arrive. Android delivers
/// inexact alarms late, so nothing counts as ignored before this has passed.
const reminderGrace = Duration(hours: 1);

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

  /// Whether the pending reminder's time has come but it may still arrive.
  bool inGrace(DateTime now) {
    final pending = lastScheduledAt;
    return pending != null &&
        !pending.isAfter(now) &&
        pending.add(reminderGrace).isAfter(now);
  }

  // Times are saved in UTC: the alarm goes off at one moment, which a local
  // time without a zone would misstate after a flight.
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'minutesOfDay': minutesOfDay,
    'ignoredCount': ignoredCount,
    if (lastScheduledAt != null)
      'lastScheduledAt': lastScheduledAt!.toUtc().toIso8601String(),
    if (lastIgnoredAt != null)
      'lastIgnoredAt': lastIgnoredAt!.toUtc().toIso8601String(),
    'permissionAsked': permissionAsked,
  };

  factory ReminderState.fromJson(Map json) {
    DateTime? date(String key) {
      final v = json[key];
      return v is String ? DateTime.tryParse(v)?.toLocal() : null;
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
  /// When to send the reminder; null for none. A time that is not after now is
  /// the pending reminder, still due to arrive: leave its alarm alone.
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

  /// Whether the phone has already shown the pending reminder. It cannot arrive
  /// again, so there is nothing to wait for.
  bool delivered = false,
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
  bool waiting() => !delivered && s.inGrace(now);
  // A pending reminder whose time has passed was answered, may still arrive,
  // or was ignored.
  final pending = s.lastScheduledAt;
  if (pending != null && !pending.isAfter(now)) {
    if (refreshedSince(pending)) {
      s = s.copyWith(ignoredCount: 0, clearLastScheduledAt: true);
    } else if (!waiting()) {
      s = s.copyWith(
        ignoredCount: s.ignoredCount + 1,
        lastIgnoredAt: pending,
        clearLastScheduledAt: true,
      );
    }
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
  if (waiting()) {
    return ReminderPlan(at: s.lastScheduledAt, lesson: lesson, state: s);
  }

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
