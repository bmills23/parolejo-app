// Prints a release's notes from CHANGELOG.md as plain text for the store
// "What's new" fields (Google Play: 500 characters; App Store: 4,000).
// Run: dart run tool/release_notes.dart [VERSION]   (default: the newest)
import 'dart:io';

import 'package:esperanto12/models/changelog.dart';

void main(List<String> args) {
  final entries = parseChangelog(File('CHANGELOG.md').readAsStringSync());
  if (entries.isEmpty) {
    stderr.writeln('CHANGELOG.md has no releases.');
    exit(1);
  }
  final entry = args.isEmpty
      ? entries.first
      : entries.where((e) => e.version == args.first).firstOrNull;
  if (entry == null) {
    stderr.writeln('No release ${args.first} in CHANGELOG.md.');
    exit(1);
  }
  final notes = storeNotes(entry);
  stdout.writeln(notes);
  stderr.writeln('(${entry.version}: ${notes.length} characters)');
}
