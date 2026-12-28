import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_version.dart';
import 'translators_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About & credits')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _SectionHeader('App'),
            const _BodyText(
              'Parolejo is a free, open Esperanto course app. It is an '
              'unofficial project: not affiliated with, sponsored by, or '
              'endorsed by the course authors, esperanto12.net, or UEA.',
            ),
            const _SectionHeader(
              'Course: Esperanto in 12 Lessons (Zagreb method)',
            ),
            const _BodyText(
              'Authors: Zlatko Tišljar, Spomenka Štimec, Ivica Špoljarec, '
              'Roger Imbert. Narration: Emilio Cid. Lesson illustrations: '
              'Carlos Devizia. Digitization and website: the '
              'kurso-zagreba-metodo contributors (Georg Jähnig and others). '
              'Copyright (c) the course authors and contributors.',
            ),
            const _BodyText(
              'Lesson texts are licensed CC BY-ND 4.0 and are reproduced '
              'verbatim in this app, with no modifications.',
            ),
            const _BodyText(
              'The interactive word lookup and morpheme breakdown are display '
              'aids and do not change the text.',
            ),
            const _LinkTile(
              title: 'CC BY-ND 4.0 legal code',
              url: 'https://creativecommons.org/licenses/by-nd/4.0/legalcode',
            ),
            const _BodyText(
              'All other course material (vocabulary, grammar notes, '
              'exercises, narration audio, lesson illustrations) is licensed '
              'CC BY 4.0.',
            ),
            const _LinkTile(
              title: 'CC BY 4.0 legal code',
              url: 'https://creativecommons.org/licenses/by/4.0/legalcode',
            ),
            const _BodyText(
              'Modifications to that material in this app: converted from the '
              'source YAML to JSON; in the introduction, grammar notes and '
              'after-the-course pages, links fixed and HTML tags replaced with '
              'plain text; one place-name meaning (Montokalva) added to the '
              'English vocabulary; the lesson illustrations converted to WebP; '
              'the narration by Emilio Cid re-encoded for mobile, timed word '
              'by word against the lesson text, and cut into single-word clips '
              'with their volume evened out; and one vulgar exercise answer in '
              'lesson 12 replaced, in 14 course languages.',
            ),
            const _LinkTile(
              title: 'Course source',
              url: 'https://github.com/Esperanto/kurso-zagreba-metodo',
            ),
            const _LinkTile(
              title: 'Course authors, as the course project lists them',
              url:
                  'https://github.com/Esperanto/kurso-zagreba-metodo/blob/master/AUTHORS.md',
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate),
              title: const Text('Translators'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TranslatorsScreen()),
              ),
            ),
            const _SectionHeader('Dictionary'),
            const _BodyText(
              'Dictionary: ESPDIC (Esperanto-English Dictionary) by Paul '
              'Denisowski, licensed CC BY 3.0. This app bundles a modified '
              'copy: duplicate entries are merged, a small number of explicit '
              'or offensive entries are removed, and some glosses are '
              'corrected. The unmodified source and the full list of changes '
              'are in the project repository.',
            ),
            const _LinkTile(
              title: 'ESPDIC readme',
              url:
                  'http://www.denisowski.org/Esperanto/ESPDIC/espdic_readme.html',
            ),
            const _LinkTile(
              title: 'CC BY 3.0 legal code',
              url: 'https://creativecommons.org/licenses/by/3.0/legalcode',
            ),
            const _SectionHeader('Reading library'),
            const _BodyText(
              'Reading texts are original simplified Esperanto retellings of '
              'public-domain works (for example tales by Hans Christian '
              'Andersen, who died in 1875), written by Bryan Mills with AI '
              'assistance for this app. They are '
              'graded for comprehensible-input reading and are not '
              'reproductions of any existing translation.',
            ),
            const _BodyText(
              'Some appendix material (affix worked-examples and color '
              'derivation) is original content written for this app with AI '
              'assistance, beyond '
              'the source course.',
            ),
            const _BodyText(
              'The comprehension questions in Refresh are original Esperanto '
              'questions by Bryan Mills, drafted with AI assistance. Their '
              'answer choices are quoted from the lesson texts.',
            ),
            const _BodyText(
              'The licensed content is provided as-is, without warranties of '
              'any kind; see the license texts for the full disclaimers.',
            ),
            const _BodyText(
              'App source code is licensed MIT (see the LICENSE file in the '
              'source repository).',
            ),
            const Divider(height: 32),
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: const Text('Open-source package licenses'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Parolejo',
                applicationVersion: appVersion,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _BodyText extends StatelessWidget {
  final String text;
  const _BodyText(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

class _LinkTile extends StatelessWidget {
  final String title;
  final String url;
  const _LinkTile({required this.title, required this.url});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.link),
      title: Text(title),
      subtitle: Text(url),
      onTap: () async {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      },
    );
  }
}
