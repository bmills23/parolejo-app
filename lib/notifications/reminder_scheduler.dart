import 'dart:async';
import 'dart:io' show File, Directory, Platform;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Schedules the single refresh reminder. Local only: nothing leaves the
/// device.
abstract class ReminderScheduler {
  /// Asks the system for permission to notify; true when granted.
  Future<bool> requestPermission();

  /// Whether the system lets the app notify. Never prompts, and says true when
  /// it cannot tell.
  Future<bool> notificationsAllowed();

  /// Whether the scheduled reminder has yet to be delivered. Says true when it
  /// cannot tell.
  Future<bool> isPending();

  Future<void> schedule({
    required DateTime at,
    required int lesson,
    required String title,
    required String body,

    /// The lesson illustration, shown large when the reminder is expanded.
    Uint8List? picture,
  });

  /// Removes the reminder, whether pending or already showing.
  Future<void> cancel();

  /// The lesson of the reminder that opened the app, if one did. Each tap is
  /// reported once, here or in [taps], so this can be asked on every resume.
  Future<int?> launchLesson();

  /// Lessons of reminders tapped while the app is running.
  Stream<int> get taps;
}

/// Used until main() supplies the real one, and in tests that don't care.
class NoopReminderScheduler implements ReminderScheduler {
  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<bool> notificationsAllowed() async => false;

  @override
  Future<bool> isPending() async => true;

  @override
  Future<void> schedule({
    required DateTime at,
    required int lesson,
    required String title,
    required String body,
    Uint8List? picture,
  }) async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<int?> launchLesson() async => null;

  @override
  Stream<int> get taps => const Stream.empty();
}

class LocalReminderScheduler implements ReminderScheduler {
  static const _id = 1;
  static const _channel = 'com.bryanmills.parolejo.refresh';
  static const _channelName = 'Refresh reminders';
  static const _channelDescription =
      'Reminders to review lessons you have finished';

  Future<NotificationDetails> _details(
    String title,
    String body,
    Uint8List? picture,
  ) async {
    // The picture goes to a file and the notification carries its path: the
    // bytes themselves, inlined, overflow Android's 1 MB binder limit when
    // the alarm fires (TransactionTooLargeException, seen on a device).
    FilePathAndroidBitmap? bitmap;
    if (picture != null && Platform.isAndroid) {
      try {
        final dir = await getApplicationSupportDirectory();
        final file = File('${dir.path}/refresh_picture.webp');
        await file.writeAsBytes(picture, flush: true);
        bitmap = FilePathAndroidBitmap(file.path);
      } on Object {
        bitmap = null;
      }
    }
    final attachments = <DarwinNotificationAttachment>[];
    if (picture != null && Platform.isIOS) {
      // iOS attachments take PNG, not WebP. iOS copies the file into its own
      // store when the request is added, so a temp file is enough.
      try {
        final codec = await ui.instantiateImageCodec(picture, targetWidth: 400);
        final frame = await codec.getNextFrame();
        final png = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (png != null) {
          final file = File('${Directory.systemTemp.path}/refresh_picture.png');
          await file.writeAsBytes(png.buffer.asUint8List(), flush: true);
          attachments.add(DarwinNotificationAttachment(file.path));
        }
      } on Object {
        // No picture; the reminder still has its text.
      }
    }
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channel,
        _channelName,
        channelDescription: _channelDescription,
        largeIcon: bitmap,
        styleInformation: bitmap == null
            ? BigTextStyleInformation(body)
            : BigPictureStyleInformation(
                bitmap,
                contentTitle: title,
                summaryText: body,
                hideExpandedLargeIcon: true,
              ),
      ),
      iOS: DarwinNotificationDetails(attachments: attachments),
    );
  }

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<int>.broadcast();
  bool _zoneReady = false;

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          '@drawable/ic_launcher_monochrome',
        ),
        // Ask only when the learner turns reminders on, never at launch.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        // With no listener yet, leave the tap for launchLesson to find.
        if (!_taps.hasListener) return;
        final lesson = _take(response.payload);
        if (lesson != null) _taps.add(lesson);
      },
    );
  }

  /// Reminders already reported as tapped. The system keeps returning the one
  /// that opened the current screen.
  final _taken = <String>{};

  /// Unique to one reminder: the lesson, then when it goes off.
  static String _payload(int lesson, DateTime at) =>
      '$lesson@${at.millisecondsSinceEpoch}';

  /// The lesson of a tapped reminder; null if this tap was reported before.
  int? _take(String? payload) {
    if (payload == null || !_taken.add(payload)) return null;
    return int.tryParse(payload.split('@').first);
  }

  Future<void> _ensureZone() async {
    if (_zoneReady) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } on Object {
      // Unknown zone: tz.local stays UTC, and TZDateTime.from below still
      // converts the local DateTime to the same instant.
    }
    _zoneReady = true;
  }

  /// The learner can switch off the reminder channel alone, which leaves the
  /// app-wide permission granted. A channel not created yet is not blocked.
  Future<bool> _channelBlocked(
    AndroidFlutterLocalNotificationsPlugin android,
  ) async {
    try {
      final channels = await android.getNotificationChannels() ?? [];
      return channels.any(
        (c) => c.id == _channel && c.importance == Importance.none,
      );
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final granted = await android.requestNotificationsPermission() ?? false;
      return granted && !await _channelBlocked(android);
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<bool> notificationsAllowed() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        if (await android.areNotificationsEnabled() == false) return false;
        return !await _channelBlocked(android);
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return (await ios?.checkPermissions())?.isEnabled ?? true;
    } on Object {
      return true;
    }
  }

  @override
  Future<bool> isPending() async {
    try {
      final requests = await _plugin.pendingNotificationRequests();
      return requests.any((r) => r.id == _id);
    } on Object {
      return true;
    }
  }

  @override
  Future<void> schedule({
    required DateTime at,
    required int lesson,
    required String title,
    required String body,
    Uint8List? picture,
  }) async {
    await _ensureZone();
    await _plugin.zonedSchedule(
      id: _id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: await _details(title, body, picture),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: _payload(lesson, at),
    );
  }

  @override
  Future<void> cancel() => _plugin.cancel(id: _id);

  @override
  Future<int?> launchLesson() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return _take(details?.notificationResponse?.payload);
  }

  @override
  Stream<int> get taps => _taps.stream;
}
