import 'package:flutter/material.dart';

/// Renders the structured Esperanto correlative ("table words") grid from the
/// appendices `tableWords` data: {rows:[{stem,meaning}], cols:[{ending,meaning}],
/// cells:{stem:{ending:{eo,en}}}}. Each word is a row prefix + a column ending.
class TableWordsGrid extends StatelessWidget {
  final Map<String, dynamic> data;
  const TableWordsGrid({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final rows = (data['rows'] as List).cast<Map>();
    final cols = (data['cols'] as List).cast<Map>();
    final cells = data['cells'] as Map;
    final scheme = Theme.of(context).colorScheme;
    const rowHeight = 64.0;

    Widget head(String label, String meaning) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontWeight: FontWeight.bold, color: scheme.primary),
        ),
        if (meaning.isNotEmpty)
          Text(meaning, style: Theme.of(context).textTheme.bodySmall),
      ],
    );

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Each correlative is a row prefix + a column ending '
            '(for example ki- + -o = kio).',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DataTable(
                headingRowHeight: rowHeight,
                dataRowMinHeight: rowHeight,
                dataRowMaxHeight: rowHeight,
                columnSpacing: 16,
                columns: const [DataColumn(label: SizedBox(width: 36))],
                rows: [
                  for (final r in rows)
                    DataRow(
                      cells: [
                        DataCell(head('${r['stem']}-', '${r['meaning']}')),
                      ],
                    ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: rowHeight,
                    dataRowMinHeight: rowHeight,
                    dataRowMaxHeight: rowHeight,
                    columnSpacing: 16,
                    columns: [
                      for (final c in cols)
                        DataColumn(
                          label: head('-${c['ending']}', '${c['meaning']}'),
                        ),
                    ],
                    rows: [
                      for (final r in rows)
                        DataRow(
                          cells: [
                            for (final c in cols)
                              _cell(
                                context,
                                (cells[r['stem']] as Map)[c['ending']] as Map,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  DataCell _cell(BuildContext context, Map cell) {
    final eo = (cell['eo'] ?? '') as String;
    final en = (cell['en'] ?? '') as String;
    return DataCell(
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(eo, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (en.isNotEmpty)
            Text(
              en,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}
