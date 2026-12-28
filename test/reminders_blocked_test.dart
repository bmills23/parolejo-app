import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/notifications/reminder_scheduler.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_reminder_scheduler.dart';

/// The learner turned reminders on in the app, then blocked its notifications
/// in the phone's settings.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2027, 1, 20, 10);
  const normal = 'A reminder on the day a finished lesson is due';
  const blocked = 'Reminders blocked. Allow them in phone settings.';
  late FakeReminderScheduler scheduler;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
    scheduler = FakeReminderScheduler()..allowed = false;
    await ReviewStore().save(markDone(3, DateTime(2027, 1, 10)));
    await ReviewStore().saveReminder(
      ReminderState(
        enabled: true,
        permissionAsked: true,
        ignoredCount: 1,
        lastIgnoredAt: DateTime(2027, 1, 17, 19),
        lastScheduledAt: DateTime(2027, 1, 19, 19),
      ),
    );
  });

  test('blocked: nothing is scheduled and no miss is counted', () async {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        reminderSchedulerProvider.overrideWithValue(scheduler),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(refreshControllerProvider);
    await controller.reschedule();
    expect(scheduler.scheduled, isEmpty);
    var r = await ReviewStore().reminder();
    expect(r.enabled, isTrue);
    expect(r.ignoredCount, 1);
    expect(r.lastScheduledAt, isNull);

    // Allowed again in the phone's settings.
    scheduler.allowed = true;
    await controller.reschedule();
    expect(scheduler.scheduled.single.lesson, 3);
    r = await ReviewStore().reminder();
    expect(r.ignoredCount, 1);
    expect(r.lastScheduledAt, DateTime(2027, 1, 20, 19));
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool switchedOn(WidgetTester tester) => tester
      .widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Refresh reminders'),
      )
      .value;

  testWidgets('Settings says so and the switch still works', (tester) async {
    await pumpSettings(tester);
    expect(find.text(blocked), findsOneWidget);
    expect(find.text(normal), findsNothing);
    expect(scheduler.calls, isNot(contains('request')));
    expect(switchedOn(tester), isTrue);
    await tester.tap(find.text('Refresh reminders'));
    await tester.pumpAndSettle();
    expect(switchedOn(tester), isFalse);
    expect(find.text(normal), findsOneWidget);
    expect(find.text(blocked), findsNothing);
  });

  testWidgets('allowed reminders keep the usual subtitle', (tester) async {
    scheduler.allowed = true;
    await pumpSettings(tester);
    expect(find.text(normal), findsOneWidget);
    expect(find.text(blocked), findsNothing);
  });

  testWidgets('coming back from phone settings clears the message', (
    tester,
  ) async {
    await pumpAppFlow(
      tester,
      overrides: [
        clockProvider.overrideWithValue(() => now),
        reminderSchedulerProvider.overrideWithValue(scheduler),
      ],
    );
    final context = tester.element(find.byType(Scaffold).first);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text(blocked), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    scheduler.allowed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(blocked), findsNothing);
    expect(find.text(normal), findsOneWidget);
  });

  // The Android side is a stand-in here; a phone has to confirm the rest.
  group('the real scheduler', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    void answer(Object? Function() reply) {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'areNotificationsEnabled' ? reply() : null,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    for (final (reply, expected) in [
      (false, false),
      (true, true),
      (null, true),
    ]) {
      test('an answer of $reply reads as $expected', () async {
        answer(() => reply);
        expect(await LocalReminderScheduler().notificationsAllowed(), expected);
      });
    }

    test('a failed check reads as allowed', () async {
      answer(() => throw PlatformException(code: 'x'));
      expect(await LocalReminderScheduler().notificationsAllowed(), isTrue);
    });

    /// The plugin's account of one channel; importance 0 is switched off.
    Map<String, Object?> channelEntry(String id, int importance) => {
      'id': id,
      'name': 'n',
      'importance': importance,
      'showBadge': true,
      'bypassDnd': false,
      'playSound': true,
      'enableLights': false,
      'enableVibration': true,
      'ledColor': 0,
      'audioAttributesUsage': 5,
    };

    void channels(List<Object?> list) {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => switch (call.method) {
          'areNotificationsEnabled' => true,
          'requestNotificationsPermission' => true,
          'getNotificationChannels' => list,
          _ => null,
        },
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    const reminders = 'com.bryanmills.parolejo.refresh';

    test('a switched off reminder channel reads as blocked', () async {
      channels([channelEntry(reminders, 0)]);
      expect(await LocalReminderScheduler().notificationsAllowed(), isFalse);
    });

    test('another channel switched off blocks nothing', () async {
      channels([
        channelEntry('com.bryanmills.parolejo.audio', 0),
        channelEntry(reminders, 3),
      ]);
      expect(await LocalReminderScheduler().notificationsAllowed(), isTrue);
    });

    test('a phone without the channel yet reads as allowed', () async {
      channels([]);
      expect(await LocalReminderScheduler().notificationsAllowed(), isTrue);
    });

    test('turning reminders on is refused while the channel is off', () async {
      channels([channelEntry(reminders, 0)]);
      expect(await LocalReminderScheduler().requestPermission(), isFalse);
    });

    test('turning reminders on works with the channel on', () async {
      channels([channelEntry(reminders, 3)]);
      expect(await LocalReminderScheduler().requestPermission(), isTrue);
    });
  });
}
