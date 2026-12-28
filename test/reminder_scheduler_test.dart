import 'package:esperanto12/notifications/reminder_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real scheduler over a stand-in for the plugin's Android side.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late LocalReminderScheduler scheduler;

  /// The payload of the pending reminder.
  String? pending;

  /// The payload in the intent of the current activity, which Android keeps
  /// until another intent arrives.
  String? intent;

  Map<String, Object?> response(String payload) => {
    'notificationId': 1,
    'notificationResponseType': 0,
    'payload': payload,
  };

  /// Android hands a tap to the activity that is already open.
  Future<void> tapWhileOpen(String payload) async {
    intent = payload;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        MethodCall('didReceiveNotificationResponse', response(payload)),
      ),
      (_) {},
    );
    await pumpEventQueue();
  }

  Future<String> schedule(DateTime at, int lesson) async {
    await scheduler.schedule(at: at, lesson: lesson, title: 't', body: 'b');
    return pending!;
  }

  setUp(() async {
    pending = intent = null;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'initialize':
          return true;
        case 'zonedSchedule':
          pending = (call.arguments as Map)['payload'] as String;
        case 'getNotificationAppLaunchDetails':
          return {
            'notificationLaunchedApp': intent != null,
            if (intent != null) 'notificationResponse': response(intent!),
          };
        case 'pendingNotificationRequests':
          return [
            if (pending != null) {'id': 1, 'payload': pending},
          ];
      }
      return null;
    });
    scheduler = LocalReminderScheduler();
    await scheduler.init();
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  final evening = DateTime(2030, 1, 21, 19);

  test('a tap that opened the app is reported once', () async {
    intent = await schedule(evening, 3);
    expect(await scheduler.launchLesson(), 3);
    expect(await scheduler.launchLesson(), isNull);
  });

  test('a later reminder for the same lesson is reported again', () async {
    intent = await schedule(evening, 3);
    expect(await scheduler.launchLesson(), 3);
    intent = await schedule(evening.add(const Duration(days: 2)), 3);
    expect(await scheduler.launchLesson(), 3);
  });

  test('a tap while the app is open is not reported as a launch', () async {
    final taps = <int>[];
    final sub = scheduler.taps.listen(taps.add);
    addTearDown(sub.cancel);
    await tapWhileOpen(await schedule(evening, 3));
    expect(taps, [3]);
    expect(await scheduler.launchLesson(), isNull);
  });

  test('a reminder is pending until Android has delivered it', () async {
    await schedule(evening, 3);
    expect(await scheduler.isPending(), isTrue);
    pending = null; // The plugin drops it once shown.
    expect(await scheduler.isPending(), isFalse);
  });

  test('a tap before anyone listens is still found as a launch', () async {
    await tapWhileOpen(await schedule(evening, 3));
    expect(await scheduler.launchLesson(), 3);
  });
}
