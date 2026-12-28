import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/audio/lesson_audio_handler.dart';
import 'package:esperanto12/data/settings_store.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/settings_screen.dart';

import 'support/fake_audio_engine.dart';

/// Records the persisted text scale synchronously, so the test never races the
/// real (un-awaited) async SharedPreferences write the screen fires.
class _SpyStore extends SettingsStore {
  double? savedTextScale;

  @override
  Future<void> setTextScale(double scale) async => savedTextScale = scale;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Avoid the cached-rootBundle Future trap across asset-loading tests.
    rootBundle.clear();
  });

  // A tall surface so the whole Settings list builds and is tappable without
  // scrolling (the reset row sits at the bottom).
  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('text-size slider updates the provider and persists the scale', (
    tester,
  ) async {
    useTallSurface(tester);
    final spy = _SpyStore();
    final container = ProviderContainer(
      overrides: [settingsStoreProvider.overrideWithValue(spy)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Text size'), findsOneWidget);
    expect(container.read(textScaleProvider), 1.0);

    await tester.drag(find.byType(Slider), const Offset(200, 0));
    await tester.pumpAndSettle();

    // onChanged updated the provider; onChangeEnd persisted the same value.
    final scaled = container.read(textScaleProvider);
    expect(scaled, greaterThan(1.0));
    expect(spy.savedTextScale, scaled);
  });

  testWidgets('reset returns text size and playback speed to 1.0', (
    tester,
  ) async {
    useTallSurface(tester);
    // The reset tells the lesson player to forget its lesson.
    final container = ProviderContainer(
      overrides: [
        audioHandlerProvider.overrideWithValue(
          LessonAudioHandler(player: FakeAudioEngine()),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(textScaleProvider.notifier).state = 1.4;
    container.read(playbackSpeedProvider.notifier).state = 0.5;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reset all data'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Reset'));
    await tester.pumpAndSettle();

    expect(container.read(textScaleProvider), 1.0);
    expect(container.read(playbackSpeedProvider), 1.0);
  });
}
