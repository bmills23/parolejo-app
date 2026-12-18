import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';

class GrammarTab extends StatelessWidget {
  final String markdown;
  const GrammarTab({super.key, required this.markdown});

  @override
  Widget build(BuildContext context) => Markdown(
    data: markdown,
    padding: const EdgeInsets.all(16),
    onTapLink: (text, href, title) {
      if (href == null || href.isEmpty) return;
      launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication);
    },
  );
}
