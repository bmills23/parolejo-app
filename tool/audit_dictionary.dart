import 'dart:convert';
import 'dart:io';

import 'package:esperanto12/logic/answer_check.dart' show esperantigu;
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/morphology.dart';

import 'lib/audit.dart';
import 'lib/espdic_to_json.dart';
import 'lib/profanity.dart';

const lessonCount = 12;
const auditDir = 'tool/data/audit';

void main(List<String> args) {
  final lessonJsons = [
    for (var i = 1; i <= lessonCount; i++)
      jsonDecode(
            File(
              'assets/content/lessons/${i.toString().padLeft(2, '0')}.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
  ];
  final vocabJson =
      jsonDecode(File('assets/content/vocab.json').readAsStringSync()) as Map;
  final dictionaryJson =
      jsonDecode(File('assets/content/dictionary.json').readAsStringSync())
          as Map;
  final espdicLines = File('tool/data/espdic/espdic.txt').readAsLinesSync();

  final vocab = _vocabLookup(vocabJson);
  final vocabIndex = _vocabIndex(vocab);
  final dictionary = Dictionary.fromJson(dictionaryJson);
  final tokens = extractLessonTokens(lessonJsons);
  final unresolved = <Map<String, dynamic>>[];

  for (final token in tokens) {
    final resolution = resolveToken(token, vocab, dictionary);
    if (!resolution.resolved) {
      unresolved.add({'surface': token});
    }
  }

  final contradictions = _contradictions(tokens, vocabIndex, dictionary);
  final vetReport = vetEntries(espdicLines);
  final profanityFlags = _profanityFlags(vocabJson, dictionary, lessonJsons);

  Directory(auditDir).createSync(recursive: true);
  File('$auditDir/coverage_report.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(
      _reportJson({
        'totalTokens': tokens.length,
        'unresolvedCount': unresolved.length,
        'unresolved': unresolved,
        'contradictionCount': contradictions.length,
        'contradictions': contradictions,
        'espdicVetting': _vetReportJson(vetReport),
      }),
    ),
  );
  File('$auditDir/coverage_report.md').writeAsStringSync(
    _coverageMarkdown(
      totalTokens: tokens.length,
      unresolved: unresolved,
      contradictions: contradictions,
      vetReport: vetReport,
    ),
  );

  File('$auditDir/profanity_flagged.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(
      _reportJson({
        'flaggedCount': profanityFlags.length,
        'flags': profanityFlags.map(_flagJson).toList(),
      }),
    ),
  );
  File(
    '$auditDir/profanity_flagged.md',
  ).writeAsStringSync(_profanityMarkdown(profanityFlags));

  stdout.writeln('Coverage tokens: ${tokens.length}');
  stdout.writeln('Unresolved tokens: ${unresolved.length}');
  stdout.writeln('Contradictions: ${contradictions.length}');
  stdout.writeln('Profanity flags: ${profanityFlags.length}');
  stdout.writeln('Wrote $auditDir/coverage_report.md');
  stdout.writeln('Wrote $auditDir/coverage_report.json');
  stdout.writeln('Wrote $auditDir/profanity_flagged.md');
  stdout.writeln('Wrote $auditDir/profanity_flagged.json');
}

Map<String, List<String>> _vocabLookup(Map vocabJson) {
  final out = <String, List<String>>{};
  vocabJson.forEach((key, value) {
    if (value is! Map) return;
    final translations = value['t'];
    if (translations is List) {
      out[key.toString()] = translations
          .map((item) => item.toString())
          .toList();
    }
  });
  return out;
}

Map<String, ({String headword, List<String> glosses})> _vocabIndex(
  Map<String, List<String>> vocab,
) {
  final out = <String, ({String headword, List<String> glosses})>{};
  vocab.forEach((headword, glosses) {
    out.putIfAbsent(
      headword.toLowerCase(),
      () => (headword: headword, glosses: glosses),
    );
  });
  return out;
}

List<Map<String, dynamic>> _contradictions(
  List<String> tokens,
  Map<String, ({String headword, List<String> glosses})> vocabIndex,
  Dictionary dictionary,
) {
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (final token in tokens) {
    final normalized = esperantigu(token).toLowerCase();
    for (final candidate in candidateHeadwords(normalized)) {
      final vocabEntry = vocabIndex[candidate.toLowerCase()];
      final dictionaryEntry = dictionary.lookup(candidate);
      if (vocabEntry == null || dictionaryEntry == null) continue;

      final key = vocabEntry.headword.toLowerCase();
      if (!seen.add(key)) break;

      final vocabWords = _englishWords(vocabEntry.glosses.join(' '));
      final dictWords = _englishWords(dictionaryEntry.gloss);
      if (vocabWords.intersection(dictWords).isEmpty) {
        out.add({
          'surface': token,
          'headword': vocabEntry.headword,
          'vocabGlosses': vocabEntry.glosses,
          'dictionaryHeadword': dictionaryEntry.headword,
          'dictionaryGloss': dictionaryEntry.gloss,
        });
      }
      break;
    }
  }
  out.sort(
    (a, b) => a['headword'].toString().compareTo(b['headword'].toString()),
  );
  return out;
}

final _englishWordPattern = RegExp(r"[A-Za-z]+(?:'[A-Za-z]+)?");

Set<String> _englishWords(String text) => _englishWordPattern
    .allMatches(text.toLowerCase())
    .map((match) => match.group(0)!)
    .toSet();

List<ProfanityFlag> _profanityFlags(
  Map vocabJson,
  Dictionary dictionary,
  List<Map<String, dynamic>> lessonJsons,
) {
  final entries = <ProfanityEntry>[
    for (final row in dictionary.rows)
      (headword: row.headword, gloss: row.gloss),
    for (final entry in vocabJson.entries)
      if (entry.value is Map)
        (
          headword: entry.key.toString(),
          gloss: ((entry.value as Map)['t'] as List? ?? const [])
              .map((item) => item.toString())
              .join('; '),
        ),
    ...exerciseEntries(lessonJsons),
  ];
  final flags = scanEntries(entries);
  flags.sort((a, b) {
    final byReason = a.reason.compareTo(b.reason);
    if (byReason != 0) return byReason;
    return a.headword.compareTo(b.headword);
  });
  return flags;
}

Map<String, dynamic> _vetReportJson(EspdicVetReport report) => {
  'totalEntries': report.totalEntries,
  'skippedCommentOrBlankCount': report.skippedCommentOrBlankCount,
  'malformedLineCount': report.malformedLineCount,
  'malformedLines': report.malformedLines,
  'emptyGlossCount': report.emptyGlossCount,
  'duplicateMergeCount': report.duplicateMergeCount,
  'headwordCharsetOutlierCount': report.headwordCharsetOutliers.length,
  'headwordCharsetOutliers': report.headwordCharsetOutliers,
  'xSystemLeftoverSuspectCount': report.xSystemLeftoverSuspects.length,
  'xSystemLeftoverSuspects': report.xSystemLeftoverSuspects,
  'glossesLongerThan500CharsCount': report.glossesLongerThan500Chars.length,
  'glossesLongerThan500Chars': report.glossesLongerThan500Chars
      .map((entry) => {'headword': entry.headword, 'gloss': entry.gloss})
      .toList(),
};

Map<String, dynamic> _flagJson(ProfanityFlag flag) => {
  'headword': flag.headword,
  'gloss': flag.gloss,
  'reason': flag.reason,
};

dynamic _reportJson(dynamic value) {
  if (value is String) return _reportText(value);
  if (value is List) return value.map(_reportJson).toList();
  if (value is Map) {
    return value.map(
      (key, nestedValue) => MapEntry(key.toString(), _reportJson(nestedValue)),
    );
  }
  return value;
}

String _reportText(String value) => value.replaceAll('\u2014', '--');

String _coverageMarkdown({
  required int totalTokens,
  required List<Map<String, dynamic>> unresolved,
  required List<Map<String, dynamic>> contradictions,
  required EspdicVetReport vetReport,
}) {
  final buffer = StringBuffer()
    ..writeln('# Dictionary Coverage Audit')
    ..writeln()
    ..writeln('| Metric | Count |')
    ..writeln('| --- | ---: |')
    ..writeln('| Distinct lesson tokens | $totalTokens |')
    ..writeln('| Unresolved lesson tokens | ${unresolved.length} |')
    ..writeln(
      '| Vocab and ESPDIC gloss contradictions | ${contradictions.length} |',
    )
    ..writeln('| ESPDIC malformed lines | ${vetReport.malformedLineCount} |')
    ..writeln('| ESPDIC empty gloss entries | ${vetReport.emptyGlossCount} |')
    ..writeln(
      '| ESPDIC duplicate headwords merged | ${vetReport.duplicateMergeCount} |',
    )
    ..writeln()
    ..writeln('## Unresolved Lesson Tokens')
    ..writeln();

  if (unresolved.isEmpty) {
    buffer.writeln('None.');
  } else {
    for (final row in unresolved) {
      buffer.writeln('- ${_reportText(row['surface'].toString())}');
    }
  }

  buffer
    ..writeln()
    ..writeln('## Vocab and ESPDIC Gloss Contradictions')
    ..writeln();
  if (contradictions.isEmpty) {
    buffer.writeln('None.');
  } else {
    for (final row in contradictions) {
      buffer.writeln(
        '- ${_reportText(row['headword'].toString())}: vocab "${_reportText((row['vocabGlosses'] as List).join(', '))}", ESPDIC "${_reportText(row['dictionaryGloss'].toString())}"',
      );
    }
  }

  buffer
    ..writeln()
    ..writeln('## ESPDIC Malformed Lines')
    ..writeln();
  if (vetReport.malformedLines.isEmpty) {
    buffer.writeln('None.');
  } else {
    for (final line in vetReport.malformedLines) {
      buffer.writeln('- `${_reportText(line)}`');
    }
  }

  return buffer.toString();
}

String _profanityMarkdown(List<ProfanityFlag> flags) {
  final buffer = StringBuffer()
    ..writeln('# Profanity Scan')
    ..writeln()
    ..writeln('Flagged entries: ${flags.length}')
    ..writeln()
    ..writeln('| Reason | Headword | Gloss |')
    ..writeln('| --- | --- | --- |');
  for (final flag in flags) {
    buffer.writeln(
      '| ${_md(flag.reason)} | ${_md(flag.headword)} | ${_md(flag.gloss)} |',
    );
  }
  return buffer.toString();
}

String _md(String value) =>
    _reportText(value).replaceAll('|', r'\|').replaceAll('\n', ' ');
