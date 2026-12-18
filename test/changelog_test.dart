import 'dart:io';

import 'package:esperanto12/app_version.dart';
import 'package:esperanto12/models/changelog.dart';
import 'package:flutter_test/flutter_test.dart';

const _sample = '''
# Changelog

Notes about the file, ignored.

- not a release note

## 0.6.0 (2026-12-17)

- First change.
- A change that wraps
  onto a second line.

## 0.5.0 (2026-06-30)

- Older change.
''';

void main() {
  group('parseChangelog', () {
    test('reads releases newest first and skips the preamble', () {
      final entries = parseChangelog(_sample);
      expect(entries.map((e) => e.version), ['0.6.0', '0.5.0']);
      expect(entries.first.date, '2026-12-17');
      expect(entries.first.notes, [
        'First change.',
        'A change that wraps onto a second line.',
      ]);
      expect(entries.last.notes, ['Older change.']);
    });

    test('returns nothing for a file with no release headings', () {
      expect(parseChangelog('# Changelog\n\n- loose line\n'), isEmpty);
    });
  });

  test('compareVersions orders numerically, not as text', () {
    expect(compareVersions('0.10.0', '0.9.0'), greaterThan(0));
    expect(compareVersions('0.6.0', '0.6.0'), 0);
    expect(compareVersions('0.5.1', '1.0.0'), lessThan(0));
  });

  group('unseenEntries', () {
    final entries = parseChangelog('''
## 0.7.0 (2027-01-01)
- Future.
## 0.6.0 (2026-12-17)
- Now.
## 0.5.0 (2026-06-30)
- Before.
## 0.4.0 (2026-06-01)
- Long ago.
''');
    List<String> versions(String? lastSeen) => unseenEntries(
      entries,
      lastSeen: lastSeen,
      current: '0.6.0',
    ).map((e) => e.version).toList();

    test('an install that never recorded a version sees only this one', () {
      expect(versions(null), ['0.6.0']);
    });

    test('everything after the last seen version, up to this build', () {
      expect(versions('0.5.0'), ['0.6.0']);
      expect(versions('0.4.0'), ['0.6.0', '0.5.0']);
    });

    test('nothing once this version was seen, or after a downgrade', () {
      expect(versions('0.6.0'), isEmpty);
      expect(versions('0.7.0'), isEmpty);
    });
  });

  test('storeNotes writes one bullet line per change', () {
    final entry = parseChangelog(_sample).first;
    expect(
      storeNotes(entry),
      '• First change.\n• A change that wraps onto a second line.',
    );
  });

  group('the bundled CHANGELOG.md', () {
    final entries = parseChangelog(File('CHANGELOG.md').readAsStringSync());

    test('its newest release is this build, as pubspec.yaml says', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final name = RegExp(
        r'^version: (\d+\.\d+\.\d+)\+\d+$',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1);
      expect(entries.first.version, name);
      expect(appVersion, name);
    });

    test('releases run newest first, each dated and with notes', () {
      for (var i = 0; i < entries.length; i++) {
        expect(entries[i].date, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
        expect(entries[i].notes, isNotEmpty, reason: entries[i].version);
        if (i > 0) {
          expect(
            compareVersions(entries[i - 1].version, entries[i].version),
            greaterThan(0),
          );
        }
      }
    });

    test("the newest notes fit Google Play's 500-character limit", () {
      expect(storeNotes(entries.first).length, lessThanOrEqualTo(500));
    });
  });
}
