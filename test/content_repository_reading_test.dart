import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/data/content_repository.dart';
import 'package:esperanto12/state/providers.dart';

class _FakeBundle extends CachingAssetBundle {
  final Map<String, String> files;
  _FakeBundle(this.files);
  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final v = files[key];
    if (v == null) throw Exception('asset not found: $key');
    return v;
  }

  @override
  Future<ByteData> load(String key) async =>
      ByteData.view(Uint8List.fromList(utf8.encode(files[key] ?? '')).buffer);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('readingText loads and caches a ReadingText asset', () async {
    const id = 'ci-b1-test';
    final json =
        '{"id":"$id","title":"Provo","level":"B1","series":"",'
        '"characterThread":"","source":{"originalTitle":"T","author":"A",'
        '"translator":null,"sourceUrl":"https://e.org","license":"public-domain",'
        '"publicDomainBasis":"died 1875","adaptationNote":"retelling"},'
        '"titleTokens":[],"paragraphs":[[{"type":"word","text":"hundo",'
        '"morphemes":["hund","o"]}]],"audioAssetRef":null,"grammarNote":""}';
    final repo = ContentRepository(
      bundle: _FakeBundle({'assets/content/texts/$id.json': json}),
    );

    final rt = await repo.readingText(id);
    expect(rt.level, 'B1');
    expect(rt.paragraphs.first.first.text, 'hundo');

    final again = await repo.readingText(id);
    expect(identical(rt, again), true); // cached
  });

  test('readingTextProvider is a callable provider family', () {
    expect(readingTextProvider('ci-b1-test'), isNotNull);
  });
}
