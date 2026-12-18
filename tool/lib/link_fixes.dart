const deadEndMarkdownLinkTargets = <String>{
  'https://www.memrise.com/courses/english/esperanto/',
  'https://esperantujo.directory/',
  'http://esperantujo.directory/',
  'https://www.google.com/maps/d/u/0/edit?mid=zHwhupZfxV_M.kEbZgnHaKo-o',
  'https://www.duolingo.com/comment/9089428',
};

const markdownLinkTargetRewrites = <String, String>{
  'http://nask.esperanto-usa.org/': 'https://www.esperantic.org/en/nask/',
  'http://www.esperanto-usa.org/retbutiko/':
      'https://esperanto-usa.square.site/home',
  'http://muzaiko.info/partoprenu': 'https://muzaiko.info/',
  'http://tejo.org/duolingo/?lang=en': 'https://kontakto.tejo.org/',
  'https://www.tejo.org/tejo-aktuale/':
      'https://us12.campaign-archive.com/home/?u=b737ca73df0930d87657b85b8&id=a9437864e8',
  'https://podcasts.apple.com/tr/podcast/usone-persone/id1641931989?ign-itscg=30200&ign-itsct=podtail_podcast':
      'https://usonepersone.substack.com/podcast',
  'http://pej.pl/': 'http://junularo.pl/',
  'http://www.esperanto-gb.org/': 'https://esperanto.org.uk/',
  'https://www.youtube.com/watch?v=OquSnGAKYGc=PL3VD8MnxHymAi4Xft9l52MtPdCe_RGmXY':
      'https://www.youtube.com/watch?v=OquSnGAKYGc&list=PL3VD8MnxHymAi4Xft9l52MtPdCe_RGmXY',
  'http://bit.ly/2ce8Ok8': 'https://esperanto-usa.org/',
  'https://bit.ly/2ce8Ok8': 'https://esperanto-usa.org/',
  'http://radioverda.com/':
      'https://web.archive.org/web/20140105072945/http://radioverda.com/',
  'http://bonalingvo.org/docs/klarigoprilandonomoj.pdf':
      'https://web.archive.org/web/20181221225658/http://www.bonalingvo.org/docs/klarigoprilandonomoj.pdf',
  'http://bit.ly/koncertoj':
      'https://web.archive.org/web/20201201182820/https://list.ly/list/3MD-esperanto-music',
};

const esperanto12Origin = 'https://esperanto12.net';

String fixMarkdownLinks(String markdown) {
  var fixed = markdown;

  for (final target in deadEndMarkdownLinkTargets) {
    fixed = fixed.replaceAll(
      RegExp(
        r'^[ \t]*\* .*\[[^\]]+\]\(' +
            RegExp.escape(target) +
            r'\).*(?:\r?\n|$)',
        multiLine: true,
      ),
      '',
    );
  }

  for (final entry in markdownLinkTargetRewrites.entries) {
    fixed = fixed.replaceAll('](${entry.key})', '](${entry.value})');
  }

  return fixed.replaceAllMapped(RegExp(r'\]\((/[^)]*)\)'), (match) {
    final target = match.group(1)!;
    if (target.startsWith('//')) return match.group(0)!;
    return ']($esperanto12Origin$target)';
  });
}
