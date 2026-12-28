import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/providers.dart';
import 'widgets/table_words_grid.dart';

const _sections = [
  ('tableWords', 'Table words'),
  ('correlatives', 'Correlatives'),
  ('pronouns', 'Pronouns'),
  ('adverbs', 'Adverbs'),
  ('prepositions', 'Prepositions'),
  ('conjunctions', 'Conjunctions'),
  ('particles', 'Particles'),
  ('interjections', 'Interjections'),
  ('prefixes', 'Prefixes'),
  ('suffixes', 'Suffixes'),
  ('endings', 'Endings'),
  ('participles', 'Participles'),
  ('colors', 'Colors'),
  ('idioms', 'Idioms'),
  ('abbreviations', 'Abbreviations'),
  ('numbers', 'Numbers'),
  ('months', 'Months'),
  ('seasons', 'Seasons'),
  ('weekdays', 'Days of the week'),
];

class AppendicesScreen extends ConsumerWidget {
  const AppendicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appendicesProvider);
    final enrichment = ref.watch(enrichmentProvider).value ?? const {};
    final affixExamples = (enrichment['affixExamples'] as Map?) ?? const {};
    final colorMaking = enrichment['colorMaking'] as Map?;
    return DefaultTabController(
      length: _sections.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Appendices'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [for (final s in _sections) Tab(text: s.$2)],
          ),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (a) => SafeArea(
            top: false,
            child: TabBarView(
              children: [
                for (final s in _sections)
                  if (s.$1 == 'tableWords')
                    (a['tableWords'] is Map)
                        ? TableWordsGrid(
                            data: (a['tableWords'] as Map)
                                .cast<String, dynamic>(),
                          )
                        : const SizedBox.shrink()
                  else if (s.$1 == 'colors')
                    _Table(
                      rows: (a['colors'] as List?) ?? const [],
                      footer: colorMaking,
                    )
                  else if (s.$1 == 'prefixes' || s.$1 == 'suffixes')
                    _Table(
                      rows: (a[s.$1] as List?) ?? const [],
                      examples: affixExamples,
                    )
                  else
                    _Table(rows: (a[s.$1] as List?) ?? const []),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Table extends StatelessWidget {
  final List rows;

  /// Optional affix worked-examples keyed by row eo (shown under the row).
  final Map? examples;

  /// Optional trailing section (e.g. the color-making block) shown after the rows.
  final Map? footer;

  const _Table({required this.rows, this.examples, this.footer});

  @override
  Widget build(BuildContext context) {
    final makingExamples = (footer?['examples'] as List?) ?? const [];
    return ListView.builder(
      itemCount: rows.length + (footer != null ? 1 : 0),
      itemBuilder: (c, i) {
        if (i >= rows.length) {
          // Footer section (color making).
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                Text(
                  'Making more colors',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (footer?['intro'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: Text(footer!['intro'] as String),
                  ),
                for (final e in makingExamples.cast<Map>())
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${e['eo']}  ',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(text: '${e['en']}'),
                          if (e['note'] != null)
                            TextSpan(
                              text: '  (${e['note']})',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
        final row = rows[i] as Map;
        final en = (row['en'] ?? '') as String;
        final ex = examples?[row['eo']] as List?;
        // Not a ListTile: that caps the gloss at the height of one row, and
        // some glosses run to several lines.
        final theme = Theme.of(context);
        return MergeSemantics(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 24, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                      ),
                      child: Text(
                        row['eo'] as String,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (en.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          en,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (ex != null && ex.isNotEmpty) const SizedBox(height: 4),
                for (final e in (ex ?? const []).cast<Map>())
                  Text(
                    'e.g. ${e['eo']} = ${e['en']}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
