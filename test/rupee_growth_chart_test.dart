import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_calendar/logic/dashboard_metrics.dart';
import 'package:stock_calendar/logic/dates.dart';
import 'package:stock_calendar/widgets/dashboard/rupee_growth_chart.dart';

void main() {
  testWidgets('growth chart scrolls from the first day and lists symbols', (
    tester,
  ) async {
    final start = DateTime(2026, 1, 1);
    final dates = [for (var i = 0; i < 100; i++) addDays(start, i)];
    final report = RupeeGrowthReport(
      dates: dates,
      omitted: 2,
      lines: [
        RupeeGrowthLine(
          symbol: 'INFY',
          values: [for (var i = 0; i < 100; i++) 1 + i * 0.01],
        ),
        RupeeGrowthLine(
          symbol: 'TCS',
          values: [for (var i = 0; i < 100; i++) i < 10 ? null : 1.0],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RupeeGrowthChart(report: report)),
      ),
    );
    await tester.pump();

    expect(find.text('INFY'), findsOneWidget);
    expect(find.text('TCS'), findsOneWidget);
    expect(find.text('Rs 1'), findsNothing);
    expect(find.text('2 symbols were left out of this plot.'), findsOneWidget);
    expect(find.text('Swipe sideways for later days.'), findsOneWidget);

    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.axis, Axis.horizontal);
    expect(scroll.position.pixels, 0);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });
}
