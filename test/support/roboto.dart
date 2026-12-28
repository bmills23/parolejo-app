import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the Roboto that ships with the Flutter SDK. The default test font
/// draws every letter as a full square, far wider than on a phone, so width
/// checks need a real one.
Future<void> loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
    );
    final bytes = file.readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
