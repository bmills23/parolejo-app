// Emits assets/content/texts/<id>.json from a reviewed authoring file.
// Run: dart run tool/convert_reading_texts.dart tool/data/reading/<name>.authoring.json
import 'dart:convert';
import 'dart:io';
import 'lib/reading_to_json.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/convert_reading_texts.dart <authoring.json>',
    );
    exit(2);
  }
  final a =
      jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final asset = buildReadingAsset(a);
  final id = asset['id'] as String;
  Directory('assets/content/texts').createSync(recursive: true);
  final out = 'assets/content/texts/$id.json';
  File(out).writeAsStringSync(jsonEncode(asset));
  stdout.writeln(
    'wrote $out (${(asset['paragraphs'] as List).length} paragraphs)',
  );
}
