// Records the checksums of the upstream lesson texts that
// test/lesson_texts_upstream_test.dart compares the bundled lessons with.
// Run: dart run tool/lesson_text_checksums.dart [path-to-kurso-zagreba-metodo]
import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'lib/lesson_text.dart';

const _out = 'test/data/lesson_text_checksums.json';

void main(List<String> args) {
  final src = args.isNotEmpty ? args[0] : '../kurso-zagreba-metodo';
  final head = Process.runSync('git', ['-C', src, 'rev-parse', 'HEAD']);
  final changes = Process.runSync('git', [
    '-C',
    src,
    'status',
    '--porcelain',
    '--',
    'enhavo/netradukenda/tekstoj',
  ]);
  if (head.exitCode != 0 || '${changes.stdout}'.isNotEmpty) {
    stderr.writeln('$src must be a git checkout with unchanged lesson texts.');
    exit(1);
  }
  final lessons = <String, String>{};
  for (var i = 1; i <= 12; i++) {
    final nn = '$i'.padLeft(2, '0');
    final text =
        loadYaml(
              File(
                '$src/enhavo/netradukenda/tekstoj/$nn.yml',
              ).readAsStringSync(),
            )
            as Map;
    lessons[nn] = upstreamTextChecksum(
      text['titolo'] as List,
      text['paragrafoj'] as List,
    );
  }
  File(_out).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'source': 'github.com/Esperanto/kurso-zagreba-metodo, enhavo/netradukenda/tekstoj', 'commit': '${head.stdout}'.trim(), 'lessons': lessons})}\n',
  );
  stdout.writeln('wrote $_out');
}
