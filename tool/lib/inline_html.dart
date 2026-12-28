// Inline HTML in the source course's translated Markdown.
//
// The course website renders these tags; the app does not. flutter_markdown
// (and plain Text widgets) show a raw tag as literal text, so the converter
// replaces each tag the source uses with a plain-text equivalent, and
// `test/inline_html_test.dart` fails if any other tag reaches the bundle.

/// Unicode directional isolates: the plain-text equivalent of `<bdi>`.
const _leftToRightIsolate = '\u2066';
const _rightToLeftIsolate = '\u2067';
const _firstStrongIsolate = '\u2068';
const _popDirectionalIsolate = '\u2069';

final _bdiOpen = RegExp(r'<bdi(?:\s+dir="(ltr|rtl|auto)")?\s*>');
final _bdiClose = RegExp(r'</bdi\s*>');
final _boldTag = RegExp(r'</?b\s*>');

/// Emphasis markers directly inside an isolate boundary.
final _markersAfterIsolateStart = RegExp(
  '([$_leftToRightIsolate$_rightToLeftIsolate$_firstStrongIsolate])([*_]+)',
);
final _markersBeforeIsolateEnd = RegExp('([*_]+)($_popDirectionalIsolate)');

/// Any HTML-looking tag. Autolinks (`<https://...>`, `<name@host>`) are
/// Markdown, not HTML, and are filtered out by [remainingHtmlTags].
final _anyTag = RegExp(r'</?[a-zA-Z][^<>\n]*>');

/// Replaces the inline HTML used by the source course with text the app can
/// render:
///
/// - `<bdi dir="ltr">X</bdi>` (Esperanto inside right-to-left prose) becomes
///   `X` wrapped in a left-to-right isolate, so the bidi layout is unchanged.
/// - `<b>X</b>` becomes Markdown strong, `**X**`, which is how the
///   left-to-right languages in the source already mark the same examples.
///
/// Emphasis markers that touch a `<bdi>` tag from the inside are moved outside
/// the isolate (`<bdi>**-a**</bdi>` becomes `**` + isolate(`-a`) + `**`). The
/// Markdown parser decides whether a marker opens or closes emphasis from its
/// neighbouring characters, and an isolate character in between makes it read
/// markers such as `**-a**` as literal asterisks. The move is invisible: the
/// isolate characters keep their place relative to the visible text.
String inlineHtmlToText(String markdown) {
  return markdown
      .replaceAllMapped(_bdiOpen, (m) {
        switch (m.group(1)) {
          case 'ltr':
            return _leftToRightIsolate;
          case 'rtl':
            return _rightToLeftIsolate;
          default:
            return _firstStrongIsolate;
        }
      })
      .replaceAll(_bdiClose, _popDirectionalIsolate)
      .replaceAll(_boldTag, '**')
      .replaceAllMapped(
        _markersAfterIsolateStart,
        (m) => '${m.group(2)}${m.group(1)}',
      )
      .replaceAllMapped(
        _markersBeforeIsolateEnd,
        (m) => '${m.group(2)}${m.group(1)}',
      );
}

/// HTML tags still present in [text], in order of appearance. Empty when the
/// text is safe to bundle.
List<String> remainingHtmlTags(String text) {
  return _anyTag
      .allMatches(text)
      .map((m) => m.group(0)!)
      .where((tag) => !tag.contains('://') && !tag.contains('@'))
      .toList();
}
