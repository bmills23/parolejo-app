/// When finished lessons come back for a refresh. Pure: no Flutter, no
/// storage, no clock of its own.
library;

/// Days from the anchor to refresh 1, 2, 3 and 4.
const refreshIntervalsDays = [1, 3, 7, 21];

/// Days between refreshes after the fourth.
const laterIntervalDays = 60;

/// What the app remembers about reviewing one lesson.
class LessonReviewState {
  final int lesson;

  /// When the lesson was marked done; null while it is not done.
  final DateTime? doneAt;
  final int refreshCount;
  final DateTime? lastRefreshAt;

  /// Word forms whose meaning the learner revealed in the last refresh.
  final List<String> missedWords;
  final String? missedQuestionId;
  final int? missedCompleteRow;

  /// First word index of the last Listen sentence, to avoid repeating it.
  final int? lastSentenceStart;
  final String? lastQuestionId;

  const LessonReviewState({
    required this.lesson,
    this.doneAt,
    this.refreshCount = 0,
    this.lastRefreshAt,
    this.missedWords = const [],
    this.missedQuestionId,
    this.missedCompleteRow,
    this.lastSentenceStart,
    this.lastQuestionId,
  });

  Map<String, dynamic> toJson() => {
    'lesson': lesson,
    if (doneAt != null) 'doneAt': doneAt!.toIso8601String(),
    'refreshCount': refreshCount,
    if (lastRefreshAt != null)
      'lastRefreshAt': lastRefreshAt!.toIso8601String(),
    'missedWords': missedWords,
    if (missedQuestionId != null) 'missedQuestionId': missedQuestionId,
    if (missedCompleteRow != null) 'missedCompleteRow': missedCompleteRow,
    if (lastSentenceStart != null) 'lastSentenceStart': lastSentenceStart,
    if (lastQuestionId != null) 'lastQuestionId': lastQuestionId,
  };

  factory LessonReviewState.fromJson(Map json) {
    DateTime? date(String key) {
      final v = json[key];
      return v is String ? DateTime.tryParse(v) : null;
    }

    return LessonReviewState(
      lesson: json['lesson'] as int,
      doneAt: date('doneAt'),
      refreshCount: (json['refreshCount'] as int?) ?? 0,
      lastRefreshAt: date('lastRefreshAt'),
      missedWords: [
        for (final w in (json['missedWords'] as List?) ?? const []) '$w',
      ],
      missedQuestionId: json['missedQuestionId'] as String?,
      missedCompleteRow: json['missedCompleteRow'] as int?,
      lastSentenceStart: json['lastSentenceStart'] as int?,
      lastQuestionId: json['lastQuestionId'] as String?,
    );
  }
}

DateTime _date(DateTime t) => DateTime(t.year, t.month, t.day);

int _interval(int refreshCount) => refreshCount < refreshIntervalsDays.length
    ? refreshIntervalsDays[refreshCount]
    : laterIntervalDays;

/// The local calendar day the lesson is next due, or null when not done.
DateTime? dueDay(LessonReviewState s) {
  final done = s.doneAt;
  if (done == null) return null;
  final last = s.lastRefreshAt;
  final anchor = _date(last != null && last.isAfter(done) ? last : done);
  return DateTime(
    anchor.year,
    anchor.month,
    anchor.day + _interval(s.refreshCount),
  );
}

/// Lessons due on or before [now]'s day, most overdue first, ties by lesson.
List<int> dueLessons(Iterable<LessonReviewState> states, DateTime now) {
  final today = _date(now);
  final due = <(int, DateTime)>[];
  for (final s in states) {
    final d = dueDay(s);
    if (d != null && !d.isAfter(today)) due.add((s.lesson, d));
  }
  due.sort((a, b) {
    final byDay = a.$2.compareTo(b.$2);
    return byDay != 0 ? byDay : a.$1.compareTo(b.$1);
  });
  return [for (final d in due) d.$1];
}

/// The lesson most recently marked done, or null when none is done. Dates
/// after today come from [staggerLegacy] and say nothing about when a lesson
/// was finished, so they count only when there is no other.
LessonReviewState? mostRecentlyDone(
  Iterable<LessonReviewState> states,
  DateTime now,
) {
  final done = [
    for (final s in states)
      if (s.doneAt != null) s,
  ]..sort((a, b) => a.doneAt!.compareTo(b.doneAt!));
  if (done.isEmpty) return null;
  final today = _date(now);
  return done.lastWhere(
    (s) => !_date(s.doneAt!).isAfter(today),
    orElse: () => done.first,
  );
}

/// Done dates for lessons finished before review tracking existed: the lowest
/// lesson is due today, each next one a day later.
Map<int, DateTime> staggerLegacy(List<int> doneWithoutDate, DateTime now) {
  final sorted = [...doneWithoutDate]..sort();
  final today = _date(now);
  return {
    for (var k = 0; k < sorted.length; k++)
      sorted[k]: DateTime(today.year, today.month, today.day - 1 + k),
  };
}

LessonReviewState markDone(int lesson, DateTime now) =>
    LessonReviewState(lesson: lesson, doneAt: now);

LessonReviewState markNotDone(int lesson) => LessonReviewState(lesson: lesson);

/// The state after a finished refresh. Only a refresh of a due lesson moves
/// the schedule a step; "Refresh anyway" only moves the anchor.
LessonReviewState recordRefresh(
  LessonReviewState s,
  DateTime now, {
  required bool wasDue,
  required List<String> missedWords,
  String? missedQuestionId,
  int? missedCompleteRow,
  required int sentenceStart,
  String? questionId,
}) => LessonReviewState(
  lesson: s.lesson,
  doneAt: s.doneAt,
  refreshCount: wasDue ? s.refreshCount + 1 : s.refreshCount,
  lastRefreshAt: now,
  missedWords: List.unmodifiable(missedWords),
  missedQuestionId: missedQuestionId,
  missedCompleteRow: missedCompleteRow,
  lastSentenceStart: sentenceStart,
  lastQuestionId: questionId,
);
