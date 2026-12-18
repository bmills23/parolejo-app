import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Drives integration_test runs and saves screenshots taken with
/// binding.takeScreenshot. Output dir comes from SCREENSHOT_DIR (defaults
/// to /tmp/parolejo-store/screenshots-out).
Future<void> main() async {
  final dir =
      Platform.environment['SCREENSHOT_DIR'] ??
      '/tmp/parolejo-store/screenshots-out';
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('$dir/$name.png');
      await file.create(recursive: true);
      await file.writeAsBytes(bytes);
      return true;
    },
  );
}
