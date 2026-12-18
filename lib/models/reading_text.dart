import 'word.dart';
import 'lesson.dart';

const _levels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};

class ReadingSource {
  final String originalTitle;
  final String author;
  final String? translator;
  final String sourceUrl;
  final String license;
  final String publicDomainBasis;
  final String adaptationNote;

  const ReadingSource({
    required this.originalTitle,
    required this.author,
    required this.translator,
    required this.sourceUrl,
    required this.license,
    required this.publicDomainBasis,
    required this.adaptationNote,
  });

  factory ReadingSource.fromJson(Map json) {
    String req(String k) {
      final v = json[k];
      if (v is! String || v.isEmpty) {
        throw FormatException('ReadingSource missing required "$k"');
      }
      return v;
    }

    return ReadingSource(
      originalTitle: req('originalTitle'),
      author: req('author'),
      translator: json['translator'] as String?,
      sourceUrl: req('sourceUrl'),
      license: req('license'),
      publicDomainBasis: req('publicDomainBasis'),
      adaptationNote: req('adaptationNote'),
    );
  }
}

class ReadingText {
  final String id;
  final String title;
  final String level;
  final String series;
  final String characterThread;
  final ReadingSource source;
  final List<WordToken> titleTokens;
  final List<List<WordToken>> paragraphs;
  final String? audioAssetRef;
  final String grammarNote;

  const ReadingText({
    required this.id,
    required this.title,
    required this.level,
    required this.series,
    required this.characterThread,
    required this.source,
    required this.titleTokens,
    required this.paragraphs,
    required this.audioAssetRef,
    required this.grammarNote,
  });

  factory ReadingText.fromJson(Map json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('ReadingText missing "id"');
    }
    final level = json['level'];
    if (level is! String || !_levels.contains(level)) {
      throw FormatException('ReadingText "$id" has invalid level "$level"');
    }
    final source = json['source'];
    if (source is! Map) {
      throw FormatException('ReadingText "$id" missing "source" provenance');
    }
    List<WordToken> tokens(dynamic list) =>
        (list as List).map((w) => WordToken.fromJson(w as Map)).toList();
    return ReadingText(
      id: id,
      title: (json['title'] ?? '') as String,
      level: level,
      series: (json['series'] ?? '') as String,
      characterThread: (json['characterThread'] ?? '') as String,
      source: ReadingSource.fromJson(source),
      titleTokens: tokens(json['titleTokens'] ?? const []),
      paragraphs: (json['paragraphs'] as List? ?? const [])
          .map(tokens)
          .toList(),
      audioAssetRef: json['audioAssetRef'] as String?,
      grammarNote: (json['grammarNote'] ?? '') as String,
    );
  }

  /// Forward-compat seam: render through the existing full lesson screen.
  /// Not used by the slice-1 ReadingScreen, which renders paragraphs directly.
  Lesson toLesson() => Lesson(
    index: 0,
    titleText: title,
    title: titleTokens,
    paragraphs: paragraphs,
    grammar: grammarNote,
    translate: const [],
    complete: const [],
    translateAnswer: const [],
  );
}
