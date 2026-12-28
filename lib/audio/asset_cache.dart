import 'dart:io' show File, PathNotFoundException;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// just_audio plays an asset from a copy it makes in the cache directory the
/// first time, and reuses that copy whenever the file exists. This removes
/// all the copies, so the next load makes a new one.
Future<void> clearAudioCache() async {
  try {
    await AudioPlayer.clearAssetCache();
  } on PathNotFoundException {
    // Nothing has been cached yet.
  }
}

/// Removes the copy of [asset] if it differs from the recording in the app.
/// A good copy stays, because the other player may have it open. The path is
/// the one just_audio 0.10 uses, which it does not expose.
Future<void> removeDamagedCopy(String asset) async {
  final cache = (await getTemporaryDirectory()).path;
  final copy = File('$cache/just_audio_cache/assets/$asset');
  if (!await copy.exists()) return;
  final original = Uint8List.sublistView(await rootBundle.load(asset));
  if (listEquals(await copy.readAsBytes(), original)) return;
  await copy.delete();
}

/// Loads assets into one player, replacing a damaged copy. A copy cut short
/// by a full disk would otherwise fail on every later launch as well.
class AssetLoader {
  AssetLoader({this.removeDamaged = removeDamagedCopy});
  final Future<void> Function(String asset) removeDamaged;

  int _latest = 0;

  /// Runs [load], which plays [asset]; if it fails, removes a damaged copy and
  /// tries once more, unless the player has been asked for something else
  /// meanwhile.
  Future<void> run(String asset, Future<void> Function() load) async {
    final request = ++_latest;
    try {
      await load();
    } on PlayerInterruptedException {
      rethrow;
    } on Object {
      if (request != _latest) rethrow;
      try {
        await removeDamaged(asset);
      } on Object {
        // The second try reports what is wrong.
      }
      if (request != _latest) rethrow;
      await load();
    }
  }
}

/// Clears copies made by another version of the app: a recording can change
/// while its file name stays the same.
Future<void> refreshAudioCache({
  required String version,
  required Future<String?> Function() cachedBy,
  required Future<void> Function(String version) setCachedBy,
  Future<void> Function() clearCache = clearAudioCache,
}) async {
  if (await cachedBy() == version) return;
  try {
    await clearCache();
  } on Object {
    return; // Old copies still play; the next launch tries again.
  }
  await setCachedBy(version);
}
