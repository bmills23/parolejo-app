final _whitespaceRun = RegExp(r'\s+');

List<String> splitTopLevelGloss(String gloss) {
  final parts = <String>[];
  final buffer = StringBuffer();
  var depth = 0;

  void flush() {
    final value = buffer.toString().trim();
    buffer.clear();
    if (value.isNotEmpty) parts.add(value);
  }

  for (var i = 0; i < gloss.length; i++) {
    final char = gloss[i];
    if (char == '(') {
      depth++;
      buffer.write(char);
    } else if (char == ')') {
      if (depth > 0) depth--;
      buffer.write(char);
    } else if (depth == 0 && (char == ',' || char == ';')) {
      flush();
    } else {
      buffer.write(char);
    }
  }

  flush();
  return parts;
}

Set<String> strictGlossSenses(String gloss) {
  return {
    for (final sense in splitTopLevelGloss(gloss)) _normalizeStrictSense(sense),
  }..remove('');
}

Set<String> englishAnswerGlossVariants(String gloss) {
  final variants = <String>{};
  for (final sense in splitTopLevelGloss(gloss)) {
    final strict = _normalizeStrictSense(sense);
    if (strict.isNotEmpty) variants.add(strict);

    final stripped = _normalizeStrictSense(_stripParentheticalText(sense));
    if (stripped.isNotEmpty) variants.add(stripped);
  }
  return variants;
}

String _normalizeStrictSense(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[()]'), ' ')
      .replaceAll(_whitespaceRun, ' ')
      .trim();
}

String _stripParentheticalText(String value) {
  final buffer = StringBuffer();
  var depth = 0;

  for (var i = 0; i < value.length; i++) {
    final char = value[i];
    if (char == '(') {
      depth++;
    } else if (char == ')') {
      if (depth > 0) depth--;
    } else if (depth == 0) {
      buffer.write(char);
    }
  }

  return buffer.toString();
}
