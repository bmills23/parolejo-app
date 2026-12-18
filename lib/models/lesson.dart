import 'word.dart';
import 'exercise.dart';

class Lesson {
  final int index;
  final String titleText;
  final List<WordToken> title;
  final List<List<WordToken>> paragraphs;
  final String grammar;

  /// Esperanto description of the lesson picture, for screen readers.
  final String? imageAlt;
  final List<TranslateItem> translate;
  final List<CompleteRow> complete;
  final List<TranslateAnswerRow> translateAnswer;

  Lesson({
    required this.index,
    required this.titleText,
    required this.title,
    required this.paragraphs,
    required this.grammar,
    this.imageAlt,
    required this.translate,
    required this.complete,
    required this.translateAnswer,
  });

  factory Lesson.fromJson(Map json) {
    final ex = (json['exercises'] as Map?) ?? const {};
    List<WordToken> words(dynamic list) =>
        (list as List).map((w) => WordToken.fromJson(w)).toList();
    return Lesson(
      index: json['index'] as int,
      titleText: (json['titleText'] ?? '') as String,
      title: words(json['title'] ?? const []),
      paragraphs: (json['paragraphs'] as List? ?? const []).map(words).toList(),
      grammar: (json['grammar'] ?? '') as String,
      imageAlt: json['imageAlt'] as String?,
      translate: ((ex['translate'] ?? const []) as List)
          .map((e) => TranslateItem.fromJson(e))
          .toList(),
      complete: ((ex['complete'] ?? const []) as List)
          .map((e) => CompleteRow.fromJson(e))
          .toList(),
      translateAnswer: ((ex['translateAnswer'] ?? const []) as List)
          .map((e) => TranslateAnswerRow.fromJson(e))
          .toList(),
    );
  }
}
