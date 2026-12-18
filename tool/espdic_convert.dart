// Converts ESPDIC into the app's compact bundled dictionary asset.
// Run: dart run tool/espdic_convert.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'lib/espdic_to_json.dart';

const src = 'tool/data/espdic/espdic.txt';
const out = 'assets/content/dictionary.json';
const overrides = 'assets/content/dictionary_overrides.json';
const sampleOut = 'tool/data/espdic/sample_300.txt';

Map _jsonMapIfPresent(String path) {
  final file = File(path);
  if (!file.existsSync()) return {'fix': {}, 'add': {}, 'suppress': []};
  return jsonDecode(file.readAsStringSync()) as Map;
}

void main() {
  final lines = File(src).readAsLinesSync();
  final report = vetEntries(lines);
  final entries = applyDictionaryOverrides(
    mergeEntries(lines.map(parseEspdicLine).whereType<EspdicEntry>()),
    _jsonMapIfPresent(overrides),
  );

  Directory('assets/content').createSync(recursive: true);
  File(out).writeAsStringSync(encodeDictionary(entries));

  final sample = [...entries]..shuffle(Random(42));
  final sampleLines = sample
      .take(300)
      .map((e) => '${e.headword} : ${e.gloss}')
      .toList();
  File(sampleOut).writeAsStringSync('${sampleLines.join('\n')}\n');

  stdout.writeln('ESPDIC vetting report');
  stdout.writeln('Source lines: ${lines.length}');
  stdout.writeln(
    'Skipped comment/blank lines: ${report.skippedCommentOrBlankCount}',
  );
  stdout.writeln('Malformed lines: ${report.malformedLineCount}');
  for (final line in report.malformedLines) {
    stdout.writeln('  $line');
  }
  stdout.writeln('Empty gloss entries: ${report.emptyGlossCount}');
  stdout.writeln('Duplicate headwords merged: ${report.duplicateMergeCount}');
  stdout.writeln('Merged entries: ${report.totalEntries}');
  stdout.writeln(
    'Headword charset outliers: ${report.headwordCharsetOutliers.length}',
  );
  for (final headword in report.headwordCharsetOutliers) {
    stdout.writeln('  $headword');
  }
  stdout.writeln(
    'X-system leftover suspects: ${report.xSystemLeftoverSuspects.length}',
  );
  for (final headword in report.xSystemLeftoverSuspects) {
    stdout.writeln('  $headword');
  }
  stdout.writeln(
    'Glosses longer than 500 chars: '
    '${report.glossesLongerThan500Chars.length}',
  );
  for (final entry in report.glossesLongerThan500Chars) {
    stdout.writeln('  ${entry.headword}');
  }
  stdout.writeln('Wrote $out');
  stdout.writeln('Wrote $sampleOut');
}
