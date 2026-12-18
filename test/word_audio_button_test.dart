import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/widgets/word_audio_button.dart';

void main() {
  Widget host(String word, Map<String, String> clips) => ProviderScope(
    overrides: [wordAudioProvider.overrideWith((ref) async => clips)],
    child: MaterialApp(
      home: Scaffold(body: WordAudioButton(word: word)),
    ),
  );

  testWidgets('renders a speaker icon when the word has a clip', (
    tester,
  ) async {
    await tester.pumpWidget(host('tablo', {'tablo': 'words/abc.mp3'}));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
  });

  testWidgets('renders nothing when the word has no clip', (tester) async {
    await tester.pumpWidget(host('zzz', {'tablo': 'words/abc.mp3'}));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.volume_up_outlined), findsNothing);
  });

  testWidgets('lookup is case-insensitive (map keys are lowercased)', (
    tester,
  ) async {
    await tester.pumpWidget(host('Tablo', {'tablo': 'words/abc.mp3'}));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
  });
}
