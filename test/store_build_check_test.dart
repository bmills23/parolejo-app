import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/lib/store_build_check.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('store_build'));
  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String text) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  const dated = 'Effective date: January 5, 2027\n';
  const undated = 'Effective date: TODO-PUBLISH-DATE\n';

  test('passes when both copies are dated', () {
    write('assets/privacy-policy.md', dated);
    write('docs/privacy-policy.md', dated);
    expect(storeBuildBlockers(root.path), isEmpty);
  });

  test('blocks on the marker in either copy', () {
    write('assets/privacy-policy.md', undated);
    write('docs/privacy-policy.md', undated);
    final blockers = storeBuildBlockers(root.path);
    expect(blockers, hasLength(2));
    expect(blockers.first, contains('assets/privacy-policy.md'));
  });

  test('blocks when the policy the app ships is missing', () {
    expect(storeBuildBlockers(root.path), hasLength(1));
  });

  test('passes in the public mirror, which has no docs/', () {
    write('assets/privacy-policy.md', dated);
    expect(storeBuildBlockers(root.path), isEmpty);
  });
}
