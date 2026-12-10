import 'package:flutter/material.dart';

import '../../logic/dashboard_metrics.dart';
import 'dashboard_style.dart';

class DrawdownTable extends StatelessWidget {
  const DrawdownTable({super.key, required this.rows});

  final List<DrawdownRow> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final header = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    );
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(1.2),
        1: FlexColumnWidth(1.4),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Stock Symbol', style: header),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Max Drawdown (drop) %',
                style: header,
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  row.symbol,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  _label(row.percent),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: row.percent < 0
                        ? lossColor(Theme.of(context).brightness)
                        : scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

String _label(double percent) {
  if (percent >= 0) return '${percent.toStringAsFixed(1)}%';
  return '−${percent.abs().toStringAsFixed(1)}%';
}
