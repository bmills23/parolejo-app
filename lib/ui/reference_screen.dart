import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/providers.dart';
import 'appendices_screen.dart';
import 'markdown_screen.dart';
import 'about_screen.dart';

/// Whether the course has an after-the-course page in this language. Upstream
/// leaves it empty in many.
final _hasPostProvider = FutureProvider.family<bool, String>(
  (ref, lang) async => (await rootBundle.loadString(
    'assets/content/lang/$lang/post.md',
  )).trim().isNotEmpty,
);

/// Reference tab: appendices + the course's prose pages + about.
class ReferenceScreen extends ConsumerWidget {
  const ReferenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(courseLangProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Reference')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('Appendices'),
              subtitle: const Text(
                'Table words, affixes, numbers, colors, and more',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AppendicesScreen()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Introduction'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MarkdownScreen(
                    title: 'Introduction',
                    assetPath: 'assets/content/lang/$lang/intro.md',
                  ),
                ),
              ),
            ),
            if (ref.watch(_hasPostProvider(lang)).value ?? false)
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('After the course'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MarkdownScreen(
                      title: 'After the course',
                      assetPath: 'assets/content/lang/$lang/post.md',
                    ),
                  ),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.workspace_premium_outlined),
              title: const Text('About & credits'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy policy'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MarkdownScreen(
                    title: 'Privacy policy',
                    assetPath: 'assets/privacy-policy.md',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
