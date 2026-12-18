import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/models/exercise.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/tabs/exercise_translate_answer_tab.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    rootBundle.clear();
  });

  testWidgets(
    'uses deterministic grading until index resolves, then rechecks current text',
    (tester) async {
      final completer = Completer<Map<String, Set<String>>>();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            synonymGroupsProvider.overrideWith((ref) => completer.future),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ExerciseTranslateAnswerTab(
                lessonIndex: 1,
                rows: [
                  TranslateAnswerRow('Where is the hospital?', [
                    TranslateAnswerPart(
                      kind: 'blank',
                      label: 'hospital',
                      solvo: 'hospitalo',
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'malsanulejo');
      await tester.pump();
      _expectFieldResult(0, Icons.close);

      completer.complete({
        'hospitalo': {'malsanulejo'},
        'malsanulejo': {'hospitalo'},
      });
      await tester.pumpAndSettle();

      _expectFieldResult(0, Icons.check);
    },
  );

  test(
    'corrupt dictionary asset yields absent semantic index instead of throwing',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            final key = utf8.decode(message!.buffer.asUint8List());
            if (key != 'assets/content/dictionary.json') return null;
            return _byteData('{ not json');
          });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final index = await container.read(semanticAnswerIndexProvider.future);
      final dictionary = await container.read(dictionaryProvider.future);

      expect(index, isNull);
      expect(dictionary.lookup('hospitalo'), isNull);
    },
  );
}

ByteData _byteData(String value) {
  return ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
}

void _expectFieldResult(int index, IconData icon) {
  expect(
    find.descendant(
      of: find.byType(AnswerField).at(index),
      matching: find.byIcon(icon),
    ),
    findsOneWidget,
  );
}
