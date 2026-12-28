import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The store build check must run by itself in the builds that go to a store.
void main() {
  test('building the Android bundle runs the check', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('tool/check_store_build.dart'));
    expect(gradle, contains('"packageReleaseBundle"'));
  });

  test('archiving the iOS app runs the check, and only archiving', () {
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    final phase = RegExp(
      r'/\* Store build check \*/ = \{(.*?)\n\t\t\};',
      dotAll: true,
    ).firstMatch(project)?.group(1);
    expect(phase, isNotNull);
    expect(phase, contains('runOnlyForDeploymentPostprocessing = 1;'));
    expect(phase, contains('tool/check_store_build.dart'));
    // Ahead of the slow build. CocoaPods keeps its own check first.
    final order = RegExp(r'buildPhases = \(([^)]*)\)')
        .allMatches(project)
        .map((m) => m[1]!)
        .firstWhere((list) => list.contains('Thin Binary'));
    expect(order, contains('Store build check'));
    expect(
      order.indexOf('Store build check'),
      lessThan(order.indexOf('Run Script')),
    );
  });
}
