import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/data/content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads a lesson and vocab from the bundle', () async {
    final bundle = _FakeBundle({
      'assets/content/lang/en/lessons/01.json': jsonEncode({
        'index': 1,
        'titleText': 'Amiko Marko',
        'grammar': '# g',
        'title': [],
        'paragraphs': [],
        'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
      }),
      'assets/content/lang/en/vocab.json': jsonEncode({
        'amik': {
          't': ['friend'],
          'pos': 'radiko',
        },
      }),
    });
    final repo = ContentRepository(bundle: bundle);
    final lesson = await repo.lesson(1);
    expect(lesson.titleText, 'Amiko Marko');
    final vocab = await repo.vocab();
    expect(vocab['amik'], ['friend']);
    final pos = await repo.vocabPos();
    expect(pos['amik'], 'radiko');
  });
}

class _FakeBundle extends CachingAssetBundle {
  final Map<String, String> data;
  _FakeBundle(this.data);
  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      data[key]!;
  @override
  Future<ByteData> load(String key) async => ByteData(0);
}
