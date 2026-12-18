import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/data/content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('missing assets', () {
    test('lesson propagates bundle load errors', () async {
      final repo = ContentRepository(bundle: _ThrowingBundle());

      expect(repo.lesson(1), throwsA(isA<StateError>()));
    });

    test('vocab propagates bundle load errors', () async {
      final repo = ContentRepository(bundle: _ThrowingBundle());

      expect(repo.vocab(), throwsA(isA<StateError>()));
    });

    test('ui propagates bundle load errors', () async {
      final repo = ContentRepository(bundle: _ThrowingBundle());

      expect(repo.ui(), throwsA(isA<StateError>()));
    });

    test('appendices propagates bundle load errors', () async {
      final repo = ContentRepository(bundle: _ThrowingBundle());

      expect(repo.appendices(), throwsA(isA<StateError>()));
    });
  });

  group('corrupt JSON', () {
    test('lesson throws a FormatException', () async {
      final repo = ContentRepository(
        bundle: _FakeBundle({
          'assets/content/lang/en/lessons/01.json': '{ not json',
        }),
      );

      expect(repo.lesson(1), throwsA(isA<FormatException>()));
    });

    test('vocab throws a FormatException', () async {
      final repo = ContentRepository(
        bundle: _FakeBundle({
          'assets/content/lang/en/vocab.json': '{ not json',
        }),
      );

      expect(repo.vocab(), throwsA(isA<FormatException>()));
    });
  });

  test('vocab throws when the top-level JSON is not a map', () async {
    final repo = ContentRepository(
      bundle: _FakeBundle({
        'assets/content/lang/en/vocab.json': jsonEncode([
          {
            'amik': {
              't': ['friend'],
            },
          },
        ]),
      }),
    );

    expect(repo.vocab(), throwsA(isA<TypeError>()));
  });

  group('lesson schema drift', () {
    test('lesson throws when a required field is missing', () async {
      final repo = ContentRepository(
        bundle: _FakeBundle({
          'assets/content/lang/en/lessons/01.json': jsonEncode({
            'titleText': 'Amiko Marko',
            'title': [],
            'paragraphs': [],
            'grammar': '# g',
            'exercises': {
              'translate': [],
              'complete': [],
              'translateAnswer': [],
            },
          }),
        }),
      );

      expect(repo.lesson(1), throwsA(isA<TypeError>()));
    });

    test('lesson throws when paragraphs has the wrong type', () async {
      final repo = ContentRepository(
        bundle: _FakeBundle({
          'assets/content/lang/en/lessons/01.json': jsonEncode({
            'index': 1,
            'titleText': 'Amiko Marko',
            'title': [],
            'paragraphs': 'not a list',
            'grammar': '# g',
            'exercises': {
              'translate': [],
              'complete': [],
              'translateAnswer': [],
            },
          }),
        }),
      );

      expect(repo.lesson(1), throwsA(isA<TypeError>()));
    });
  });

  test('vocabPos defaults missing pos to an empty string', () async {
    final repo = ContentRepository(
      bundle: _FakeBundle({
        'assets/content/lang/en/vocab.json': jsonEncode({
          'amik': {
            't': ['friend'],
          },
        }),
      }),
    );

    expect(await repo.vocabPos(), {'amik': ''});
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

class _ThrowingBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) {
    throw StateError('missing asset: $key');
  }

  @override
  Future<ByteData> load(String key) async => ByteData(0);
}
