import 'dart:math';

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
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodyMedium!.copyWith(
      fontWeight: FontWeight.bold,
      color: theme.colorScheme.primary,
    );
    final meaningStyle = theme.textTheme.bodySmall!;

    // The row labels stay on screen, so they may take 40% of it and wrap.
    const stemMargin = 12.0;
    final stemWidth = MediaQuery.sizeOf(context).width * 0.4 - 2 * stemMargin;
    // The two tables below share one row height: the scaled text of a cell, or
    // the tallest row label if that wraps to more lines.
    final scaler = MediaQuery.textScalerOf(context);
    final headingHeight = 64.0 * max(1.0, scaler.scale(12) / 12);
    var rowHeight = headingHeight;
    for (final r in rows) {
      final height =
          _textHeight(context, '${r['stem']}-', labelStyle, stemWidth) +
          _textHeight(context, '${r['meaning']}', meaningStyle, stemWidth);
      rowHeight = max(rowHeight, height + 12);
    }

    Widget head(String label, String meaning) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: labelStyle),
        if (meaning.isNotEmpty) Text(meaning, style: meaningStyle),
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
                headingRowHeight: headingHeight,
                dataRowMinHeight: rowHeight,
                dataRowMaxHeight: rowHeight,
                columnSpacing: 16,
                horizontalMargin: stemMargin,
                columns: const [DataColumn(label: SizedBox(width: 36))],
                rows: [
                  for (final r in rows)
                    DataRow(
                      cells: [
                        DataCell(
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: stemWidth),
                            child: head('${r['stem']}-', '${r['meaning']}'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: headingHeight,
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

  /// The height [text] takes when wrapped to [width], as a Text widget here
  /// would draw it.
  static double _textHeight(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    if (text.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: MediaQuery.boldTextOf(context)
            ? style.copyWith(fontWeight: FontWeight.bold)
            : style,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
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
