final _xSystem = RegExp(r'[cghjsuCGHJSU]x');

Map<String, dynamic> _validateToken(dynamic tok) {
  final m = tok as Map;
  final type = m['type'];
  final text = m['text'];
  if (text is! String || text.isEmpty) {
    throw const FormatException('token missing text');
  }
  if (type == 'punct') {
    return {'type': 'punct', 'text': text};
  }
  final morphemes =
      (m['morphemes'] as List?)?.map((e) => e.toString()).toList() ??
      const <String>[];
  if (morphemes.isEmpty) {
    throw FormatException('word "$text" has empty morphemes');
  }
  if (morphemes.join() != text) {
    throw FormatException(
      'word "$text" != joined morphemes "${morphemes.join()}"',
    );
  }
  if (_xSystem.hasMatch(text)) {
    throw FormatException('word "$text" still contains x-system digraphs');
  }
  return {'type': 'word', 'text': text, 'morphemes': morphemes};
}

List<Map<String, dynamic>> _para(dynamic p) {
  final list = (p as List);
  if (list.isEmpty) throw const FormatException('empty paragraph');
  return list.map(_validateToken).toList();
}

/// Validates a reviewed authoring map and returns the canonical asset map.
Map<String, dynamic> buildReadingAsset(Map<String, dynamic> a) {
  final source = a['source'];
  if (source is! Map || source['license'] == null) {
    throw const FormatException('authoring file missing source/license');
  }
  return {
    'id': a['id'],
    'title': a['title'] ?? '',
    'level': a['level'],
    'series': a['series'] ?? '',
    'characterThread': a['characterThread'] ?? '',
    'source': source,
    'titleTokens': (a['titleTokens'] as List? ?? const [])
        .map(_validateToken)
        .toList(),
    'paragraphs': (a['paragraphs'] as List? ?? const []).map(_para).toList(),
    'audioAssetRef': a['audioAssetRef'],
    'grammarNote': a['grammarNote'] ?? '',
  };
}
