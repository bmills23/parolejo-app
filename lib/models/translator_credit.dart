/// Who upstream names for one course language (assets/content/translators.json).
class TranslatorCredit {
  final String native;
  final List<String> people;
  final List<String> ai;
  const TranslatorCredit({
    required this.native,
    this.people = const [],
    this.ai = const [],
  });

  factory TranslatorCredit.fromJson(Map json) => TranslatorCredit(
    native: json['native'] as String,
    people: (json['people'] as List).cast<String>(),
    ai: (json['ai'] as List).cast<String>(),
  );

  String get label => [
    ...people,
    if (ai.isNotEmpty) 'AI-translated (${ai.join(', ')})',
  ].join(', ');
}
