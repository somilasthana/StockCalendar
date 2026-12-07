import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../logic/dashboard_metrics.dart';
import '../../logic/dates.dart';
import 'scrolling_plot.dart';

/// Fourteen hues, far enough apart to tell the lines apart on a light or dark card.
const rupeeGrowthPalette = <Color>[
  Color(0xFFD32F2F),
  Color(0xFF1565C0),
  Color(0xFF2E7D32),
  Color(0xFFEF6C00),
  Color(0xFF6A1B9A),
  Color(0xFF00838F),
  Color(0xFF4E342E),
  Color(0xFFC2185B),
  Color(0xFF283593),
  Color(0xFF9E9D24),
  Color(0xFFAD1457),
  Color(0xFF00695C),
  Color(0xFF4527A0),
  Color(0xFF37474F),
];

class RupeeGrowthChart extends StatelessWidget {
  const RupeeGrowthChart({super.key, required this.report});

  final RupeeGrowthReport report;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (report.omitted > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              report.omitted == 1
                  ? '1 symbol was left out of this plot.'
                  : '${report.omitted} symbols were left out of this plot.',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        _GrowthPlot(report: report, scheme: scheme),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (var i = 0; i < report.lines.length; i++)
              _SymbolLegend(
                color: rupeeGrowthPalette[i % rupeeGrowthPalette.length],
                label: report.lines[i].symbol,
              ),
          ],
        ),
      ],
    );
  }
}

class _GrowthPlot extends StatelessWidget {
  const _GrowthPlot({required this.report, required this.scheme});

  final RupeeGrowthReport report;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final dates = report.dates;
    final last = dates.length - 1;
    final withYear = dates.first.year != dates.last.year;
    final values = <double>[1];
    for (final line in report.lines) {
      for (final value in line.values) {
        if (value != null) values.add(value);
      }
    }
    var low = values.reduce((a, b) => a < b ? a : b);
    var high = values.reduce((a, b) => a > b ? a : b);
    if (low > 1) low = 1;
    if (high < 1) high = 1;
    final pad = high == low ? 0.05 : (high - low) * 0.16;
    final minY = low - pad;
    final maxY = high + pad;
    final span = maxY - minY;
    final baseline = scheme.outline;
    return ScrollingPlot(
      scrollKey:
          '${dates.length}-${dates.last.toIso8601String()}-${report.lines.length}',
      itemCount: dates.length,
      visibleCount: rupeeGrowthVisibleDays,
      alignEnd: false,
      minY: minY,
      maxY: maxY,
      bottomReserved: 32,
      formatTick: (value) => '₹${value.toStringAsFixed(2)}',
      hint: 'Swipe sideways for later days.',
      builder: (width, slot) {
        return LineChart(
          LineChartData(
            minX: dates.length == 1 ? -1 : 0,
            maxX: dates.length == 1 ? 1 : last.toDouble(),
            minY: minY,
            maxY: maxY,
            gridData: chartGrid(scheme, span / 4),
            borderData: FlBorderData(show: false),
            extraLinesData: ExtraLinesData(
              extraLinesOnTop: true,
              horizontalLines: [
                HorizontalLine(
                  y: 1,
                  color: baseline,
                  strokeWidth: 1.4,
                  dashArray: const [5, 4],
                ),
              ],
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                maxContentWidth: 220,
                getTooltipColor: (_) => scheme.inverseSurface,
                getTooltipItems: (spots) => _tips(
                  spots,
                  report: report,
                  withYear: withYear,
                  color: scheme.onInverseSurface,
                ),
              ),
            ),
            titlesData: chartTitles(
              bottomReserved: 32,
              bottom: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= dates.length || !_showDate(index, last)) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  space: 4,
                  child: Text(
                    _dateLabel(dates[index], withYear: withYear),
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
            lineBarsData: [
              for (var i = 0; i < report.lines.length; i++)
                _line(
                  report.lines[i].values,
                  rupeeGrowthPalette[i % rupeeGrowthPalette.length],
                ),
            ],
          ),
        );
      },
    );
  }

  bool _showDate(int index, int last) {
    final count = report.dates.length;
    if (count <= 10) return true;
    final step = count <= 40 ? 5 : 14;
    if (index % step == 0) return true;
    return index == last && last % step > step ~/ 2;
  }
}

LineChartBarData _line(List<double?> values, Color color) {
  return LineChartBarData(
    spots: [
      for (var i = 0; i < values.length; i++)
        values[i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), values[i]!),
    ],
    isCurved: false,
    color: color,
    barWidth: 2,
    dotData: const FlDotData(show: false),
  );
}

List<LineTooltipItem?> _tips(
  List<LineBarSpot> spots, {
  required RupeeGrowthReport report,
  required bool withYear,
  required Color color,
}) {
  var shown = false;
  final items = <LineTooltipItem?>[];
  for (final spot in spots) {
    if (shown || spot.barIndex < 0 || spot.barIndex >= report.lines.length) {
      items.add(null);
      continue;
    }
    final index = spot.x.round();
    if (index < 0 || index >= report.dates.length) {
      items.add(null);
      continue;
    }
    if (report.lines[spot.barIndex].values[index] == null) {
      items.add(null);
      continue;
    }
    shown = true;
    items.add(
      LineTooltipItem(
        _tip(report, index, withYear: withYear),
        TextStyle(color: color, height: 1.3, fontSize: 11),
      ),
    );
  }
  return items;
}

String _tip(RupeeGrowthReport report, int index, {required bool withYear}) {
  final rows = <String>[_dateLabel(report.dates[index], withYear: withYear)];
  for (final line in report.lines) {
    final value = line.values[index];
    if (value == null) continue;
    rows.add('${line.symbol}  ₹${value.toStringAsFixed(2)}');
  }
  return rows.join('\n');
}

class _SymbolLegend extends StatelessWidget {
  const _SymbolLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

String _dateLabel(DateTime date, {required bool withYear}) {
  final day = dateOnly(date);
  final text = '${day.day} ${monthShort[day.month - 1]}';
  return withYear ? '$text ${day.year}' : text;
}
