import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';

/// Renders a bundled markdown asset (e.g. the intro / post-course pages).
class MarkdownScreen extends StatelessWidget {
  final String title;
  final String assetPath;
  const MarkdownScreen({
    super.key,
    required this.title,
    required this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        top: false,
        child: FutureBuilder<String>(
          future: rootBundle.loadString(assetPath),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Markdown(
              data: snap.data!,
              padding: const EdgeInsets.all(16),
              styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                a: TextStyle(
                  color: theme.colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
              onTapLink: (text, href, title) async {
                final messenger = ScaffoldMessenger.of(context);
                if (href == null || href.isEmpty) {
                  messenger.hideCurrentSnackBar();
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Could not open link')),
                  );
                  return;
                }

                final uri = Uri.tryParse(href);
                final parsedHost = uri?.host;
                final host = parsedHost == null || parsedHost.isEmpty
                    ? href
                    : parsedHost;

                messenger.hideCurrentSnackBar();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Opening $host...'),
                    duration: const Duration(seconds: 2),
                  ),
                );

                try {
                  final opened = uri == null
                      ? false
                      : await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                  if (!opened) {
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(
                      SnackBar(content: Text('Could not open $host')),
                    );
                  }
                } catch (_) {
                  messenger.hideCurrentSnackBar();
                  messenger.showSnackBar(
                    SnackBar(content: Text('Could not open $host')),
                  );
                }
              },
            );
          },
        ),
      ),
    );
  }
}
