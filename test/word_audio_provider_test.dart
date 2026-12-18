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
    'wordAudioProvider returns empty map when the manifest is missing',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (_) async => null);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(await container.read(wordAudioProvider.future), isEmpty);
    },
  );

  test(
    'wordAudioProvider returns empty map when the manifest is corrupt',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            'flutter/assets',
            (_) async => _byteData('{ not json'),
          );
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(await container.read(wordAudioProvider.future), isEmpty);
    },
  );
}

ByteData _byteData(String value) =>
    ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
