const levelOrder = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
const _thresholds = {
  'A1': 0.98,
  'A2': 0.97,
  'B1': 0.96,
  'B2': 0.95,
  'C1': 0.95,
  'C2': 0.95,
};

class LevelScore {
  final double coverage;
  final List<String> outOfTier; // distinct roots not in the cumulative tier
  const LevelScore(this.coverage, this.outOfTier);
}

int _rank(String level) => levelOrder.indexOf(level);

/// Fraction of root tokens whose root is known at or below [target], plus the
/// distinct out-of-tier roots.
LevelScore scoreLevel(
  List<String> rootTokens,
  Map<String, String> tiers,
  String target,
) {
  if (rootTokens.isEmpty) return const LevelScore(1.0, []);
  final targetRank = _rank(target);
  var known = 0;
  final out = <String>{};
  for (final r in rootTokens) {
    final lv = tiers[r];
    if (lv != null && _rank(lv) <= targetRank) {
      known++;
    } else {
      out.add(r);
    }
  }
  return LevelScore(known / rootTokens.length, out.toList()..sort());
}

/// Lowest level whose coverage threshold the text meets; C2 if none do.
String estimateLevel(List<String> rootTokens, Map<String, String> tiers) {
  for (final level in levelOrder) {
    if (scoreLevel(rootTokens, tiers, level).coverage >= _thresholds[level]!) {
      return level;
    }
  }
  return 'C2';
}
