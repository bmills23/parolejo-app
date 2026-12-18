class TranslateItem {
  final String prompt;
  final String solvo;
  TranslateItem(this.prompt, this.solvo);
  factory TranslateItem.fromJson(Map j) =>
      TranslateItem(j['prompt'] as String, j['solvo'] as String);
}

class CompleteSegment {
  final bool isBlank;
  final String text; // text kind
  final String solvo; // blank kind
  CompleteSegment({required this.isBlank, this.text = '', this.solvo = ''});
  factory CompleteSegment.fromJson(Map j) => j['kind'] == 'blank'
      ? CompleteSegment(isBlank: true, solvo: j['solvo'] as String)
      : CompleteSegment(isBlank: false, text: j['text'] as String);
}

class CompleteRow {
  final List<CompleteSegment> segments;

  /// The whole sentence in the course language; null where upstream has none.
  final String? translation;
  CompleteRow(this.segments, {this.translation});
  factory CompleteRow.fromJson(Map j) => CompleteRow(
    (j['segments'] as List).map((s) => CompleteSegment.fromJson(s)).toList(),
    translation: j['translation'] as String?,
  );
}

class TranslateAnswerPart {
  final String kind; // 'blank' | 'punct'
  final String label;
  final String solvo;
  final String text;
  TranslateAnswerPart({
    required this.kind,
    this.label = '',
    this.solvo = '',
    this.text = '',
  });
  factory TranslateAnswerPart.fromJson(Map j) => TranslateAnswerPart(
    kind: j['kind'] as String,
    label: (j['label'] ?? '') as String,
    solvo: (j['solvo'] ?? '') as String,
    text: (j['text'] ?? '') as String,
  );
}

class TranslateAnswerRow {
  final String demando;
  final List<TranslateAnswerPart> parts;
  TranslateAnswerRow(this.demando, this.parts);
  factory TranslateAnswerRow.fromJson(Map j) => TranslateAnswerRow(
    j['demando'] as String,
    (j['parts'] as List).map((p) => TranslateAnswerPart.fromJson(p)).toList(),
  );
}
