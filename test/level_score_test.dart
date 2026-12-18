import 'package:flutter_test/flutter_test.dart';
import '../tool/lib/level_score.dart';

void main() {
  // tier map: root -> the level at which it first becomes known
  final tiers = {'hund': 'A1', 'kat': 'A1', 'cheval': 'B1', 'rar': 'C2'};

  test('coverage at a level counts roots in that cumulative tier', () {
    final s = scoreLevel(['hund', 'kat', 'cheval'], tiers, 'B1');
    expect(s.coverage, closeTo(1.0, 0.001));
    expect(s.outOfTier, isEmpty);
  });

  test('out-of-tier roots are reported for the target level', () {
    final s = scoreLevel(['hund', 'rar'], tiers, 'A1');
    expect(s.coverage, closeTo(0.5, 0.001));
    expect(s.outOfTier, contains('rar'));
  });

  test('estimateLevel returns the lowest level meeting its threshold', () {
    expect(estimateLevel(['hund', 'kat'], tiers), 'A1');
    expect(estimateLevel(['hund', 'kat', 'cheval'], tiers), 'B1');
  });
}
