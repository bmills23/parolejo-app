/// First lesson in 1..[total] whose done flag is not true, or null when the
/// whole course is done. Pure: progress is a map of lesson index -> done.
int? nextUnfinishedLesson(Map<int, bool> done, int total) {
  for (var i = 1; i <= total; i++) {
    if (done[i] != true) return i;
  }
  return null;
}

/// Number of lessons marked done.
int doneCount(Map<int, bool> done) => done.values.where((d) => d).length;
