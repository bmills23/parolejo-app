// Converts the CC-licensed source YAML into the app's bundled JSON assets.
// English is written to assets/content/ (the app's default paths); every ready
// language is also written to assets/content/lang/<code>/ for the in-app course
// language picker, alongside a languages.json manifest and translators.json,
// the names shown on the Translators page.
// Run: dart run tool/convert.dart [path-to-kurso-zagreba-metodo]
import 'dart:convert';
import 'dart:io';
import 'package:yaml/yaml.dart';
import 'lib/inline_html.dart';
import 'lib/link_fixes.dart';
import 'lib/yaml_to_json.dart';

dynamic _yaml(String path) {
  final content = File(path).readAsStringSync();
  try {
    return loadYaml(content);
  } on YamlException {
    // Some upstream vortaro files have duplicate top-level keys, which the YAML
    // parser rejects. Drop later duplicates (keep first) and retry. Only the
    // flat key:value vocabulary files hit this; complex files parse cleanly.
    return loadYaml(_dropDuplicateTopLevelKeys(content));
  }
}

String _dropDuplicateTopLevelKeys(String content) {
  final keyLine = RegExp(r'^(\S[^:]*):');
  final seen = <String>{};
  final kept = <String>[];
  for (final line in content.split('\n')) {
    final m = keyLine.firstMatch(line);
    if (m != null && !seen.add(m.group(1)!))
      continue; // duplicate top-level key
    kept.add(line);
  }
  return kept.join('\n');
}

Map _jsonMapIfPresent(String path) {
  final file = File(path);
  if (!file.existsSync()) return {'fix': {}, 'add': {}, 'suppress': []};
  return jsonDecode(file.readAsStringSync()) as Map;
}

/// Reads a translated Markdown file from the source course and makes it
/// renderable in the app: dead and relative links fixed, inline HTML replaced
/// by plain-text equivalents.
String _markdown(String path) =>
    inlineHtmlToText(fixMarkdownLinks(File(path).readAsStringSync()));

List<Map> _yamlMapsIn(String dir) => Directory(dir)
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.yml'))
    .map((f) => Map.from(_yaml(f.path) as Map))
    .toList();

/// Generates the language-dependent content for [lang] into [out]. When
/// [isRoot] the filenames match the app's legacy English paths (ui_en.json);
/// otherwise it writes ui.json. The corrections in [overridesPath] are English
/// glosses, so only English gets them. [exerciseOverridesPath] corrects Translate
/// answers, keyed by language, lesson and prompt. Throws if a required source file is
/// missing (the caller skips that language).
void generateLang(
  String src,
  String out,
  String lang, {
  required bool isRoot,
  required String overridesPath,
  required String exerciseOverridesPath,
}) {
  final exerciseOverrides = File(exerciseOverridesPath).existsSync()
      ? (jsonDecode(File(exerciseOverridesPath).readAsStringSync())
                as Map)[lang]
            as Map?
      : null;
  final tradVortaro = '$src/enhavo/tradukenda/$lang/vortaro';
  Directory('$out/lessons').createSync(recursive: true);

  // Vocabulary (all category files in tradukenda/<lang>/vortaro).
  final vocabCats = Directory(tradVortaro)
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.yml'))
      .map(
        (f) => (
          category: f.uri.pathSegments.last.replaceAll('.yml', ''),
          data: _yaml(f.path) as Map,
        ),
      )
      .toList();
  var vocab = mergeVocab(vocabCats);
  if (lang == 'en') {
    vocab = applyVocabOverrides(vocab, _jsonMapIfPresent(overridesPath));
  }
  File('$out/vocab.json').writeAsStringSync(jsonEncode(vocab));

  // UI strings (fasado).
  final uiMaps = _yamlMapsIn('$src/enhavo/tradukenda/$lang/fasado');
  File(
    '$out/${isRoot ? 'ui_en.json' : 'ui.json'}',
  ).writeAsStringSync(jsonEncode(mergeUi(uiMaps)));

  // Standalone prose pages: introduction + after-the-course.
  final intro = _markdown('$src/enhavo/tradukenda/$lang/enkonduko.md');
  final post = _markdown('$src/enhavo/tradukenda/$lang/post.md');
  File('$out/intro.md').writeAsStringSync(intro);
  File('$out/post.md').writeAsStringSync(post);

  // Appendices. Numbers/months/seasons/weekdays come from the translated
  // vortaro (which carries the glosses), not the untranslated ordoj lists.
  final appendices = {
    'numbers': orderedTable(_yaml('$tradVortaro/cifero.yml')),
    'months': orderedTable(_yaml('$tradVortaro/monato.yml')),
    'seasons': orderedTable(_yaml('$tradVortaro/sezono.yml')),
    'weekdays': orderedTable(_yaml('$tradVortaro/tago_en_la_semajno.yml')),
    'prepositions': orderedTable(_yaml('$tradVortaro/prepozicio.yml')),
    'conjunctions': orderedTable(_yaml('$tradVortaro/konjunkcio.yml')),
    'prefixes': orderedTable(_yaml('$tradVortaro/prefikso.yml')),
    'suffixes': orderedTable(_yaml('$tradVortaro/sufikso.yml')),
    'colors': orderedTable(_yaml('$tradVortaro/koloro.yml')),
    'idioms': orderedTable(_yaml('$tradVortaro/grava_esprimo.yml')),
    'correlatives': orderedTable(_yaml('$tradVortaro/tabelvorto.yml')),
    // The structured correlative grid (rows x endings).
    'tableWords': buildTableWords(
      _yaml('$tradVortaro/tabelvorto.yml'),
      _yaml('$tradVortaro/tabelvorto-klarigo.yml'),
    ),
    // Further source categories surfaced as appendix tables.
    'adverbs': orderedTable(_yaml('$tradVortaro/adverbo.yml')),
    'pronouns': orderedTable(_yaml('$tradVortaro/pronomo.yml')),
    'participles': orderedTable(_yaml('$tradVortaro/participo.yml')),
    'particles': orderedTable(_yaml('$tradVortaro/partikulo.yml')),
    'interjections': orderedTable(_yaml('$tradVortaro/interjekcio.yml')),
    'abbreviations': orderedTable(_yaml('$tradVortaro/mallongigo.yml')),
    'endings': orderedTable(_yaml('$tradVortaro/finajxo.yml')),
  };
  File('$out/appendices.json').writeAsStringSync(jsonEncode(appendices));

  // Lessons 01..12. Lesson text + the complete-the-sentence exercise are
  // shared (netradukenda); grammar + the two translate exercises are per-lang.
  // The picture file writes 08 and 09 without quotes, so YAML reads those two
  // keys as numbers.
  final images = {
    for (final e
        in (_yaml('$src/enhavo/netradukenda/lecionaj_bildoj.yml') as Map)
            .entries)
      e.key.toString().padLeft(2, '0'): e.value,
  };
  for (var i = 1; i <= 12; i++) {
    final nn = i.toString().padLeft(2, '0');
    final text = _yaml('$src/enhavo/netradukenda/tekstoj/$nn.yml') as Map;
    final grammar = _markdown('$src/enhavo/tradukenda/$lang/gramatiko/$nn.md');
    final ex1 = _yaml('$src/enhavo/tradukenda/$lang/ekzercoj/traduku/$nn.yml');
    final ex2 = _yaml(
      '$src/enhavo/netradukenda/ekzercoj/kompletigu-la-frazojn/$nn.yml',
    );
    final ex2Translations = File(
      '$src/enhavo/tradukenda/$lang/ekzercoj/kompletigu/$nn.yml',
    );
    final ex3 = _yaml(
      '$src/enhavo/tradukenda/$lang/ekzercoj/traduku-kaj-respondu/$nn.yml',
    );

    final titleTokens = parseParagraph(text['titolo']);
    final lesson = {
      'index': i,
      'title': titleTokens,
      'titleText': titleTokens
          .map((w) => w['text'])
          .join(' ')
          .replaceAll(' .', '')
          .trim(),
      'paragraphs': (text['paragrafoj'] as List)
          .where((p) => p != null)
          .map(parseParagraph)
          .toList(),
      'grammar': grammar,
      if (images[nn] case {'alt': final alt}) 'imageAlt': alt.toString(),
      'exercises': {
        'translate': applyExerciseOverrides(
          parseTranslate(ex1),
          exerciseOverrides?[nn] as Map?,
        ),
        'complete': parseComplete(
          ex2,
          translations: ex2Translations.existsSync()
              ? _yaml(ex2Translations.path) as List
              : null,
        ),
        'translateAnswer': parseTranslateAnswer(ex3),
      },
    };
    File('$out/lessons/$nn.json').writeAsStringSync(jsonEncode(lesson));
  }
}

void main(List<String> args) {
  final src = args.isNotEmpty
      ? args[0]
      : Directory.current.uri.resolve('../kurso-zagreba-metodo').toFilePath();
  final out = Directory.current.uri.resolve('assets/content').toFilePath();

  final overridesPath = '$out/vocab_overrides.json';
  final exerciseOverridesPath = Directory.current.uri
      .resolve('tool/data/exercise_overrides.json')
      .toFilePath();

  // English at the legacy root paths (the app's default).
  generateLang(
    src,
    out,
    'en',
    isRoot: true,
    overridesPath: overridesPath,
    exerciseOverridesPath: exerciseOverridesPath,
  );
  stderr.writeln('wrote en (root)');

  // Every ready language into assets/content/lang/<code>/, plus a manifest.
  final lingvoj = _yaml('$src/agordoj/lingvoj.yml') as Map;
  final manifest = <Map<String, String>>[];
  final credits = <Map<String, dynamic>>[];
  for (final entry in lingvoj.entries) {
    final code = entry.key.toString();
    final info = entry.value;
    if (info is! Map || info['stato'] != 'preta') continue;
    final nom = info['nomo'];
    final native = (nom is Map ? nom['fontlingve'] : null)?.toString() ?? code;
    final eo = (nom is Map ? nom['esperante'] : null)?.toString() ?? code;
    try {
      generateLang(
        src,
        '$out/lang/$code',
        code,
        isRoot: false,
        overridesPath: overridesPath,
        exerciseOverridesPath: exerciseOverridesPath,
      );
      manifest.add({
        'code': code,
        'native': native,
        'esperante': eo,
        if (isAiTranslated(info)) 'aiTranslated': 'true',
      });
      credits.add(translatorCredit(code, native, info));
    } catch (e) {
      // Remove the partial directory created before the failure.
      final dir = Directory('$out/lang/$code');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      stderr.writeln('skip $code: $e');
    }
  }
  manifest.sort((a, b) => a['native']!.compareTo(b['native']!));
  File('$out/languages.json').writeAsStringSync(jsonEncode(manifest));
  credits.sort(
    (a, b) => (a['native'] as String).compareTo(b['native'] as String),
  );
  File('$out/translators.json').writeAsStringSync(jsonEncode(credits));
  stderr.writeln('languages: ${manifest.length}');
}
