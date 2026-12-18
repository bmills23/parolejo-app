import 'package:flutter_test/flutter_test.dart';

import '../tool/lib/link_fixes.dart';

void main() {
  group('fixMarkdownLinks', () {
    test('drops each configured dead-end bullet line only', () {
      const targets = [
        'https://www.memrise.com/courses/english/esperanto/',
        'https://esperantujo.directory/',
        'http://esperantujo.directory/',
        'https://www.google.com/maps/d/u/0/edit?mid=zHwhupZfxV_M.kEbZgnHaKo-o',
        'https://www.duolingo.com/comment/9089428',
      ];

      for (final target in targets) {
        final markdown = [
          'before',
          '* Dead link: [resource]($target)',
          'after',
          '',
        ].join('\n');

        expect(fixMarkdownLinks(markdown), 'before\nafter\n');
      }
    });

    test('rewrites a configured target and keeps the link text', () {
      const markdown =
          'Listen to [Usone Persone](https://podcasts.apple.com/tr/podcast/usone-persone/id1641931989?ign-itscg=30200&ign-itsct=podtail_podcast).';

      expect(
        fixMarkdownLinks(markdown),
        'Listen to [Usone Persone](https://usonepersone.substack.com/podcast).',
      );
    });

    test('prefixes site-relative markdown links', () {
      expect(
        fixMarkdownLinks('See [table words](/he/tabelvortoj/).'),
        'See [table words](https://esperanto12.net/he/tabelvortoj/).',
      );
    });

    test('leaves other absolute links untouched', () {
      const markdown = 'Visit [example](https://example.com/path).';

      expect(fixMarkdownLinks(markdown), markdown);
    });

    test('leaves text without links unchanged', () {
      const markdown = 'Plain paragraph with no markdown links.';

      expect(fixMarkdownLinks(markdown), markdown);
    });
  });
}
