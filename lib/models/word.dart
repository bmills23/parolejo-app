class WordToken {
  final bool isPunct;
  final String text;
  final List<String> morphemes;
  const WordToken({
    required this.isPunct,
    required this.text,
    required this.morphemes,
  });

  factory WordToken.fromJson(Map json) => WordToken(
    isPunct: json['type'] == 'punct',
    text: json['text'] as String,
    morphemes:
        (json['morphemes'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
  );
}
