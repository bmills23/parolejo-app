import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/state/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(rootBundle.clear);
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    rootBundle.clear();
  });

  ByteData bd(String s) =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(s)));

  test('loads and parses the synonym asset', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async {
          final key = utf8.decode(message!.buffer.asUint8List());
          if (key == 'assets/content/answer_synonyms.json') {
            return bd('[["hospitalo","malsanulejo"]]');
          }
          return null;
        });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final m = await c.read(synonymGroupsProvider.future);
    expect(m['hospitalo'], {'malsanulejo'});
  });

  test('missing asset degrades to empty map', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async => null);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(await c.read(synonymGroupsProvider.future), isEmpty);
  });
}
