import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_calendar/logic/dashboard_metrics.dart';
import 'package:stock_calendar/widgets/dashboard/dashboard_style.dart';
import 'package:stock_calendar/widgets/dashboard/drawdown_table.dart';

void main() {
  testWidgets('drawdown rows show a bold symbol and a red negative percent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DrawdownTable(
            rows: [
              DrawdownRow(symbol: 'AAA', percent: -25),
              DrawdownRow(symbol: 'BBB', percent: 0),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Stock Symbol'), findsOneWidget);
    expect(find.text('Max Drawdown (drop) %'), findsOneWidget);

    final symbol = tester.widget<Text>(find.text('AAA'));
    expect(symbol.style?.fontWeight, FontWeight.w700);
    expect(symbol.style?.fontSize, 12);

    final drop = tester.widget<Text>(find.text('−25.0%'));
    expect(drop.style?.fontWeight, FontWeight.w400);
    expect(drop.style?.color, lossColor(Brightness.light));

    final flat = tester.widget<Text>(find.text('0.0%'));
    expect(flat.style?.color, isNot(lossColor(Brightness.light)));
    expect(flat.style?.fontWeight, FontWeight.w400);
  });
}
