import 'dart:async';

import 'package:esperanto12/ui/home_screen.dart';
import 'package:esperanto12/ui/widgets/lesson_audio_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_flow_harness.dart';

class _Audio extends FakeLessonAudioController {
  final playing = StreamController<bool>.broadcast();

  @override
  Stream<bool> get playingStream => playing.stream;
}

void main() {
  testWidgets('the play button is named for what it does', (tester) async {
    final semantics = tester.ensureSemantics();
    final audio = _Audio();
    addTearDown(audio.dispose);
    addTearDown(audio.playing.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LessonAudioPlayer(
            controller: audio,
            lessonIndex: 1,
            title: 'Amiko',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.ancestor(
      of: find.byIcon(Icons.play_circle),
      matching: find.byType(IconButton),
    );
    expect(
      tester.getSemantics(button),
      containsSemantics(tooltip: 'Play', isButton: true),
    );

    audio.playing.add(true);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(
        find.ancestor(
          of: find.byIcon(Icons.pause_circle),
          matching: find.byType(IconButton),
        ),
      ),
      containsSemantics(tooltip: 'Pause', isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('Settings and a finished lesson are named on Home', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues({'lesson_done_1': true});
    rootBundle.clear();
    await tester.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: HomeScreen())),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(
        find.ancestor(
          of: find.byIcon(Icons.settings),
          matching: find.byType(IconButton),
        ),
      ),
      containsSemantics(tooltip: 'Settings', isButton: true),
    );
    String tile(String number) => tester
        .getSemantics(
          find.ancestor(
            of: find.widgetWithText(CircleAvatar, number),
            matching: find.byType(ListTile),
          ),
        )
        .label;
    expect(tile('1'), contains('Lesson done'));
    expect(tile('2'), isNot(contains('Lesson done')));
    semantics.dispose();
  });
}
