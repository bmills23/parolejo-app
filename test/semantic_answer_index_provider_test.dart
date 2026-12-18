import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/state/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    rootBundle.clear();
  });

  test(
    'semanticAnswerIndexProvider builds from dictionary asset rows',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            final key = utf8.decode(message!.buffer.asUint8List());
            if (key != 'assets/content/dictionary.json') return null;
            return _byteData(
              jsonEncode({
                'v': 1,
                'e': [
                  ['hospitalo', 'hospital'],
                  ['malsanulejo', 'ambulance (place), hospital, infirmary'],
                ],
              }),
            );
          });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final index = await container.read(semanticAnswerIndexProvider.future);
      final dictionary = await container.read(dictionaryProvider.future);

      expect(index, isNotNull);
      expect(
        index!.eoToEnglishAnswerVariants['hospitalo'],
        contains('hospital'),
      );
      expect(
        index.eoToEnglishAnswerVariants['malsanulejo'],
        contains('hospital'),
      );
      expect(dictionary.lookup('hospitalo')?.gloss, 'hospital');
    },
  );

  test(
    'corrupt curated asset does not discard valid dictionary rows',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            final key = utf8.decode(message!.buffer.asUint8List());
            if (key == 'assets/content/dictionary.json') {
              return _byteData(
                jsonEncode({
                  'v': 1,
                  'e': [
                    ['hospitalo', 'hospital'],
                  ],
                }),
              );
            }
            if (key == 'assets/content/answer_equivalences.json') {
              return _byteData('{ not json');
            }
            return null;
          });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final dictionary = await container.read(dictionaryProvider.future);
      final index = await container.read(semanticAnswerIndexProvider.future);

      expect(dictionary.lookup('hospitalo')?.gloss, 'hospital');
      expect(index, isNotNull);
      expect(
        index!.eoToEnglishAnswerVariants['hospitalo'],
        contains('hospital'),
      );
    },
  );
}

ByteData _byteData(String value) {
  return ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
}
