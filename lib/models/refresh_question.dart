import 'dart:convert';

/// A multiple-choice comprehension question about a lesson story, in
/// Esperanto. The options are quoted from the story; the evidence is the
/// sentence that holds the answer, as an inclusive range of word indices
/// (punctuation not counted, same indexing as the word timings).
class RefreshQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int answer;
  final int evidenceStart;
  final int evidenceEnd;

  /// Checked by a fluent reviewer; release builds show only these.
  final bool reviewed;

  const RefreshQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.answer,
    required this.evidenceStart,
    required this.evidenceEnd,
    required this.reviewed,
  });

  factory RefreshQuestion.fromJson(Map json) {
    final evidence = json['evidence'] as Map;
    return RefreshQuestion(
      id: json['id'] as String,
      question: json['question'] as String,
      options: [for (final o in json['options'] as List) o as String],
      answer: json['answer'] as int,
      evidenceStart: evidence['start'] as int,
      evidenceEnd: evidence['end'] as int,
      reviewed: (json['reviewed'] as bool?) ?? false,
    );
  }
}

/// Questions by lesson number, from assets/content/refresh_questions.json.
Map<int, List<RefreshQuestion>> parseRefreshQuestions(String source) {
  final lessons = (jsonDecode(source) as Map)['lessons'] as Map;
  return {
    for (final e in lessons.entries)
      int.parse(e.key as String): [
        for (final q in e.value as List) RefreshQuestion.fromJson(q as Map),
      ],
  };
}
