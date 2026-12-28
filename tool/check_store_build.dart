// Exits 1 and says why when the tree is not fit to ship. It runs by itself when
// the Android release bundle is packaged and when the iOS app is archived. By
// hand, from the repo root:
//   dart run tool/check_store_build.dart
import 'dart:io';

import 'lib/store_build_check.dart';

void main() {
  final blockers = storeBuildBlockers('.');
  if (blockers.isEmpty) {
    stdout.writeln('Store build check passed.');
    return;
  }
  stderr.writeln('DO NOT BUILD FOR A STORE:');
  for (final blocker in blockers) {
    stderr.writeln('- $blocker');
  }
  exitCode = 1;
}
