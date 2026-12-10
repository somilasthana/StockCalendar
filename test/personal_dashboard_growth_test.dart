import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/expertpick/memory_series_repository.dart';
import 'package:stock_calendar/models/buy_series.dart';
import 'package:stock_calendar/models/daily_bar.dart';
import 'package:stock_calendar/screens/dashboard_screen.dart';
import 'package:stock_calendar/services/notification_service.dart';
import 'package:stock_calendar/services/yahoo_price_service.dart';
import 'package:stock_calendar/state/calendar_controller.dart';

void main() {
  testWidgets('personal dashboard shows rupee growth and max drawdown', (
    tester,
  ) async {
    final calendar = await _calendar();
    addTearDown(calendar.dispose);
    final prices = _Prices([
      DailyBar(
        date: DateTime(2026, 12, 4),
        open: 100,
        high: 140,
        low: 100,
        close: 140,
      ),
      DailyBar(
        date: DateTime(2026, 12, 7),
        open: 140,
        high: 140,
        low: 100,
        close: 105,
      ),
    ]);
    addTearDown(prices.close);

    await _pump(
      tester,
      calendar: calendar,
      prices: prices,
      trigger: false,
    );

    expect(find.text('Stock Calendar Insights'), findsOneWidget);
    final list = find.byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.text('Growth of Rs 1'),
      300,
      scrollable: list,
    );
    expect(find.text('Growth of Rs 1'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Maximum Drawdown'),
      300,
      scrollable: list,
    );
    expect(find.text('Maximum Drawdown'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('−25.0%'),
      200,
      scrollable: list,
    );
    expect(find.text('AAA'), findsWidgets);
    expect(find.text('−25.0%'), findsOneWidget);
  });

  testWidgets('trigger dashboard leaves out the rupee charts', (tester) async {
    final calendar = await _calendar();
    addTearDown(calendar.dispose);
    final prices = _Prices(const []);
    addTearDown(prices.close);

    await _pump(
      tester,
      calendar: calendar,
      prices: prices,
      trigger: true,
    );

    expect(find.text('Stock Trigger Insights'), findsOneWidget);
    final list = find.byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.text('Your Portfolio Worth'),
      300,
      scrollable: list,
    );
    expect(find.text('Growth of Rs 1'), findsNothing);
    expect(find.text('Maximum Drawdown'), findsNothing);
  });
}

Future<CalendarController> _calendar() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final calendar = CalendarController(prefs, NotificationService());
  final repo = MemorySeriesRepository();
  await calendar.bindIsolated(repo);
  await Future<void>.microtask(() {});
  await repo.saveNew(
    BuySeries(
      id: 'aaa',
      stockName: 'Stock A',
      symbol: 'AAA',
      notes: '',
      anchorDate: DateTime(2026, 12, 4),
      frequency: RepeatFrequency.none,
      interval: 1,
      endType: RepeatEnd.forever,
      createdAt: DateTime.utc(2026, 12, 4),
    ),
  );
  await Future<void>.microtask(() {});
  return calendar;
}

Future<void> _pump(
  WidgetTester tester, {
  required CalendarController calendar,
  required YahooPriceService prices,
  required bool trigger,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider<CalendarController>.value(
        value: calendar,
        child: DashboardScreen(
          trigger: trigger,
          priceService: prices,
          clock: () => DateTime(2026, 12, 7),
        ),
      ),
    ),
  );
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
}

class _Prices extends YahooPriceService {
  _Prices(this.bars)
    : super(client: MockClient((_) async => http.Response('', 200)));

  final List<DailyBar> bars;

  @override
  Future<List<DailyBar>> load(
    String symbol, {
    required DateTime from,
    required DateTime to,
    bool refresh = false,
  }) async {
    return bars;
  }
}
