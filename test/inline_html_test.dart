import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The converter's code lives in tool/lib, outside the app package.
// ignore: avoid_relative_lib_imports
import '../tool/lib/inline_html.dart';

const _lri = '\u2066';
const _rli = '\u2067';
const _fsi = '\u2068';
const _pdi = '\u2069';

void main() {
  group('inlineHtmlToText', () {
    test('bdi dir=ltr becomes a left-to-right isolate', () {
      expect(
        inlineHtmlToText('أ *<bdi dir="ltr">Mi vidas.</bdi>* ب'),
        'أ *${_lri}Mi vidas.$_pdi* ب',
      );
    });

    test('bdi dir=rtl and bare bdi map to their own isolates', () {
      expect(
        inlineHtmlToText('<bdi dir="rtl">שלום</bdi> <bdi>Marko</bdi>'),
        '$_rliשלום$_pdi ${_fsi}Marko$_pdi',
      );
    });

    test('b becomes Markdown strong, also inside an isolate', () {
      expect(
        inlineHtmlToText('- *<bdi dir="ltr">Kiu<b>n</b> mi vidas?</bdi>*'),
        '- *${_lri}Kiu**n** mi vidas?$_pdi*',
      );
    });

    // The Markdown parser decides whether `**` opens or closes emphasis from
    // the characters around it. An isolate character between the marker and
    // its neighbour changes that decision (`<bdi>**-a**</bdi>` stops being
    // bold), so markers that touch a tag are moved outside the isolate.
    test('emphasis markers touching a bdi tag move outside the isolate', () {
      expect(
        inlineHtmlToText('بـ <bdi dir="ltr">**-a**</bdi>:'),
        'بـ **$_lri-a$_pdi**:',
      );
      expect(
        inlineHtmlToText('_<bdi dir="ltr">**Kio**</bdi>_ משמעותו **מה**,'),
        '_**${_lri}Kio$_pdi**_ משמעותו **מה**,',
      );
      expect(
        inlineHtmlToText('*<bdi dir="ltr">Mi vidas amiko<b>n</b></bdi>*'),
        '*${_lri}Mi vidas amiko**n$_pdi***',
      );
    });

    test('text without tags is returned unchanged', () {
      const plain = '# Alphabet\n\n- **a** as in *father* (a < b, b > a)';
      expect(inlineHtmlToText(plain), plain);
    });
  });

  group('remainingHtmlTags', () {
    test('reports tags the converter does not translate', () {
      expect(remainingHtmlTags('x <span class="eo">y</span> H<sub>2</sub>O'), [
        '<span class="eo">',
        '</span>',
        '<sub>',
        '</sub>',
      ]);
    });

    test('ignores autolinks, comparisons and converted text', () {
      expect(
        remainingHtmlTags(
          'see <https://esperanto12.net/en/> or <info@example.org>; a < b > c; '
          '${inlineHtmlToText('<bdi dir="ltr">Kiu<b>n</b></bdi>')}',
        ),
        isEmpty,
      );
    });
  });

  group('bundled content (requires generated assets)', () {
    // flutter_markdown and plain Text widgets show raw tags as literal text,
    // so nothing the converter writes may still carry one.
    test('no converter-generated file carries a raw HTML tag', () {
      const generated = {
        'vocab.json',
        'appendices.json',
        'ui.json',
        'ui_en.json',
        'intro.md',
        'post.md',
      };
      final offenders = <String>[];
      final files = Directory('assets/content')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) {
            final name = f.uri.pathSegments.last;
            final inLessons = f.parent.path.endsWith('lessons');
            return inLessons || generated.contains(name);
          });
      for (final file in files) {
        final tags = remainingHtmlTags(file.readAsStringSync());
        if (tags.isNotEmpty) {
          offenders.add('${file.path}: ${tags.take(3).join(' ')}');
        }
      }
      expect(offenders, isEmpty);
    });
  });
}
