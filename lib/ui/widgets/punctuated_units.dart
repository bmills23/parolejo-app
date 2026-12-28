import 'package:flutter/material.dart';
import '../../models/word.dart';

/// Groups each punctuation token into a tight Row with the word before it, so
/// commas and periods sit flush against the preceding word instead of floating
/// in a Wrap's inter-word spacing. Returns the list of Wrap children.
///
/// [buildWord] renders a non-punctuation token (for example a ClickableWord).
/// A punctuation token with no preceding word in the current unit (e.g. an
/// opening quote at the start of a paragraph) is emitted as a standalone Text.
List<Widget> punctuatedUnits(
  List<WordToken> tokens,
  Widget Function(WordToken word) buildWord,
) {
  final children = <Widget>[];
  final unit = <Widget>[];
  void flush() {
    if (unit.isEmpty) return;
    children.add(
      unit.length == 1
          ? unit.single
          : Row(
              mainAxisSize: MainAxisSize.min,
              // At very large font sizes a word wider than the screen wraps.
              children: [
                Flexible(child: unit.first),
                ...unit.skip(1),
              ],
            ),
    );
    unit.clear();
  }

  for (final w in tokens) {
    if (w.isPunct) {
      if (unit.isEmpty) {
        children.add(Text(w.text));
      } else {
        unit.add(Text(w.text));
      }
    } else {
      flush();
      unit.add(buildWord(w));
    }
  }
  flush();
  return children;
}
