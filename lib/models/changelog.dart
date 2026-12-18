/// One release in CHANGELOG.md: `## 0.6.0 (2026-12-17)` and its `- ` lines.
class ChangelogEntry {
  final String version;
  final String date;
  final List<String> notes;

  const ChangelogEntry({
    required this.version,
    required this.date,
    required this.notes,
  });
}

final _heading = RegExp(r'^## (\d+\.\d+\.\d+) \((\d{4}-\d{2}-\d{2})\)\s*$');

/// Parses CHANGELOG.md, newest release first. Text before the first release
/// heading (the file's own notes) is ignored. A wrapped note line is joined to
/// the note above it.
List<ChangelogEntry> parseChangelog(String markdown) {
  final entries = <ChangelogEntry>[];
  String? version;
  String? date;
  var notes = <String>[];

  void finish() {
    final v = version;
    if (v != null) {
      entries.add(ChangelogEntry(version: v, date: date ?? '', notes: notes));
    }
  }

  for (final raw in markdown.split('\n')) {
    final line = raw.trimRight();
    final match = _heading.firstMatch(line);
    if (match != null) {
      finish();
      version = match.group(1);
      date = match.group(2);
      notes = <String>[];
    } else if (version == null) {
      continue;
    } else if (line.startsWith('- ')) {
      notes.add(line.substring(2).trim());
    } else if (line.trim().isNotEmpty && notes.isNotEmpty) {
      notes[notes.length - 1] = '${notes.last} ${line.trim()}';
    }
  }
  finish();
  return entries;
}

/// Compares `MAJOR.MINOR.PATCH` strings numerically.
int compareVersions(String a, String b) {
  final x = a.split('.').map(int.parse).toList();
  final y = b.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    final c = x[i].compareTo(y[i]);
    if (c != 0) return c;
  }
  return 0;
}

/// The releases to show after an update: newer than [lastSeen] and no newer
/// than [current]. With no [lastSeen] (an install from before the app kept
/// track), only [current]'s own entry.
List<ChangelogEntry> unseenEntries(
  List<ChangelogEntry> entries, {
  required String? lastSeen,
  required String current,
}) {
  return entries.where((e) {
    if (compareVersions(e.version, current) > 0) return false;
    if (lastSeen == null) return e.version == current;
    return compareVersions(e.version, lastSeen) > 0;
  }).toList();
}

/// Plain-text release notes for the stores: one "• " line per change.
String storeNotes(ChangelogEntry entry) =>
    entry.notes.map((n) => '• $n').join('\n');
