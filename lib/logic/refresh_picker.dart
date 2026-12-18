/// Chooses what goes into one refresh of a lesson. Pure: the caller supplies
/// the lesson data, the review state and the random source.
library;

import 'dart:math';

import '../models/lesson.dart';
import '../models/refresh_question.dart';
import '../models/word.dart';
import 'refresh_schedule.dart';
import 'word_extraction.dart';

/// An inclusive range of word indices (punctuation not counted), the same
/// indexing as the lesson's word timings.
typedef WordSpan = ({int start, int end});

class RefreshPlan {
  final int lesson;
  final WordSpan listen;

  /// Word indices inside [listen], at most 4.
  final List<int> words;

  /// Index into the lesson's `complete` rows; null when it has none.
  final int? completeRow;
  final RefreshQuestion? question;

  const RefreshPlan({
    required this.lesson,
    required this.listen,
    required this.words,
    required this.completeRow,
    required this.question,
  });
}

List<WordToken> _words(Lesson lesson) => [
  for (final p in lesson.paragraphs)
    for (final w in p)
      if (!w.isPunct) w,
];

bool _endsSentence(WordToken punct) =>
    punct.text.contains('.') ||
    punct.text.contains('!') ||
    punct.text.contains('?');

/// The lesson's sentences, split after `.`, `!` or `?` and at paragraph ends.
List<WordSpan> sentenceSpans(Lesson lesson) {
  final spans = <WordSpan>[];
  var index = 0;
  int? start;
  void close() {
    if (start != null && index > start!) {
      spans.add((start: start!, end: index - 1));
    }
    start = null;
  }

  for (final p in lesson.paragraphs) {
    for (final t in p) {
      if (t.isPunct) {
        if (_endsSentence(t)) close();
        continue;
      }
      start ??= index;
      index++;
    }
    close();
  }
  return spans;
}

/// Lower-cased word forms in [lesson] that no earlier lesson uses.
Set<String> introducedForms(Lesson lesson, List<Lesson> earlier) {
  final seen = {
    for (final l in earlier) ..._words(l).map((w) => w.text.toLowerCase()),
  };
  return {
    for (final w in _words(lesson))
      if (!seen.contains(w.text.toLowerCase())) w.text.toLowerCase(),
  };
}

bool _overlaps(WordSpan s, RefreshQuestion? q) =>
    q != null && s.start <= q.evidenceEnd && q.evidenceStart <= s.end;

T _any<T>(List<T> items, Random rng) => items[rng.nextInt(items.length)];

RefreshPlan pickRefresh({
  required Lesson lesson,
  required List<Lesson> earlier,
  required List<RefreshQuestion> questions,
  required LessonReviewState state,
  required VocabLookup lookup,
  required Random rng,
}) {
  // 1. The question.
  RefreshQuestion? question;
  if (questions.isNotEmpty) {
    final missed = questions.where((q) => q.id == state.missedQuestionId);
    final fresh = questions.where((q) => q.id != state.lastQuestionId).toList();
    question = missed.isNotEmpty
        ? missed.first
        : _any(fresh.isNotEmpty ? fresh : questions, rng);
  }

  // 2. The Listen sentence: never the one holding the answer.
  final words = _words(lesson);
  final introduced = introducedForms(lesson, earlier);
  final spans = sentenceSpans(lesson).where((s) => !_overlaps(s, question));
  final notLast = spans.where((s) => s.start != state.lastSentenceStart);
  int introducedIn(WordSpan s) => [
    for (var i = s.start; i <= s.end; i++)
      if (introduced.contains(words[i].text.toLowerCase())) i,
  ].length;
  bool goodLength(WordSpan s) {
    final n = s.end - s.start + 1;
    return n >= 5 && n <= 20;
  }

  var candidates = notLast
      .where((s) => goodLength(s) && introducedIn(s) >= 2)
      .toList();
  if (candidates.isEmpty) candidates = notLast.where(goodLength).toList();
  if (candidates.isEmpty) candidates = notLast.toList();
  if (candidates.isEmpty) candidates = spans.toList();
  if (candidates.isEmpty) candidates = sentenceSpans(lesson);
  final missedWords = {for (final w in state.missedWords) w.toLowerCase()};
  bool hasMissed(WordSpan s) => [
    for (var i = s.start; i <= s.end; i++) words[i].text.toLowerCase(),
  ].any(missedWords.contains);
  final withMissed = candidates.where(hasMissed).toList();
  final listen = _any(withMissed.isNotEmpty ? withMissed : candidates, rng);

  // 3. Up to 4 words from that sentence.
  int rank(int i) {
    final form = words[i].text.toLowerCase();
    if (introduced.contains(form)) return 0;
    if (missedWords.contains(form)) return 1;
    return 2;
  }

  final indices = [
    for (var i = listen.start; i <= listen.end; i++)
      if (translateWord(words[i], lookup) != null) i,
  ]..shuffle(rng);
  indices.sort((a, b) => rank(a).compareTo(rank(b)));
  final picked = <int>[];
  final forms = <String>{};
  for (final i in indices) {
    if (picked.length == 4) break;
    if (forms.add(words[i].text.toLowerCase())) picked.add(i);
  }
  picked.sort();

  // 4. One "complete the ending" row.
  final rows = lesson.complete.length;
  final missedRow = state.missedCompleteRow;
  final completeRow = rows == 0
      ? null
      : missedRow != null && missedRow < rows
      ? missedRow
      : rng.nextInt(rows);

  return RefreshPlan(
    lesson: lesson.index,
    listen: listen,
    words: picked,
    completeRow: completeRow,
    question: question,
  );
}

/// A short line from the story for a reminder: the first sentence of 4 to 12
/// words, with its punctuation, else the lesson title.
String reminderLine(Lesson lesson) {
  for (final p in lesson.paragraphs) {
    final sentence = StringBuffer();
    var count = 0;
    for (final t in p) {
      if (t.isPunct) {
        sentence.write(t.text);
        if (_endsSentence(t)) {
          if (count >= 4 && count <= 12) return sentence.toString().trim();
          sentence.clear();
          count = 0;
        }
        continue;
      }
      if (sentence.isNotEmpty) sentence.write(' ');
      sentence.write(t.text);
      count++;
    }
  }
  return lesson.titleText;
}
