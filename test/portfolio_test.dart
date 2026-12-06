import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/models/buy_series.dart';
import 'package:stock_calendar/models/expert_run.dart';
import 'package:stock_calendar/models/saved_portfolio.dart';
import 'package:stock_calendar/services/notification_service.dart';
import 'package:stock_calendar/state/calendar_controller.dart';
import 'package:stock_calendar/widgets/import_save_dialog.dart';

BuySeries _buy(String symbol, {String id = 'b1'}) {
  return BuySeries(
    id: id,
    stockName: symbol,
    symbol: symbol,
    notes: '',
    anchorDate: DateTime(2026, 12, 3),
    frequency: RepeatFrequency.none,
    interval: 1,
    endType: RepeatEnd.forever,
    createdAt: DateTime.utc(2026, 12, 3),
  );
}

String _legacy(BuySeries buy) {
  return jsonEncode([
    {'id': buy.id, ...buy.toJson()},
  ]);
}

Future<CalendarController> _open(
  SharedPreferences prefs, {
  String uid = 'ada',
}) async {
  final calendar = CalendarController(prefs, NotificationService());
  await calendar.bind(uid: uid, firebase: false);
  return calendar;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('past buys move into My Portfolio once', () async {
    SharedPreferences.setMockInitialValues({
      'series_ada': _legacy(_buy('ITC')),
    });
    final prefs = await SharedPreferences.getInstance();
    final calendar = await _open(prefs);

    expect(calendar.selectedPortfolioName, 'My Portfolio');
    expect(calendar.series.single.symbol, 'ITC');
    expect(calendar.portfolioDirty, isFalse);
    expect(calendar.portfolios, hasLength(1));

    await prefs.setString('series_ada', _legacy(_buy('TCS', id: 'later')));
    final again = await _open(prefs);
    expect(again.series.single.symbol, 'ITC');
  });

  test('a typed existing name replaces that portfolio', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calendar = await _open(prefs);

    await calendar.storeImportedPortfolio(
      name: '  GROWTH ',
      buys: [_buy('ITC')],
    );
    await calendar.storeImportedPortfolio(
      name: 'growth',
      buys: [_buy('TCS', id: 'b2')],
    );

    expect(calendar.portfolios.map((portfolio) => portfolio.name), [
      'My Portfolio',
      'GROWTH',
    ]);
    expect(calendar.selectedPortfolioName, 'GROWTH');
    expect(calendar.series.single.symbol, 'TCS');
    expect(calendar.portfolioDirty, isFalse);
  });

  test('a new buy is stored on the open portfolio immediately', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calendar = await _open(prefs);
    final error = await calendar.createBuy(
      stockName: 'ITC Limited',
      symbol: 'itc',
      notes: '',
      day: DateTime(2026, 12, 3),
      frequency: RepeatFrequency.none,
      interval: 1,
      endType: RepeatEnd.forever,
      count: 1,
      untilDate: null,
    );
    expect(error, isNull);
    expect(calendar.portfolioDirty, isFalse);

    final again = await _open(prefs);
    expect(again.selectedPortfolioName, 'My Portfolio');
    expect(again.series.single.symbol, 'ITC');
  });

  test('delete removes the portfolio and returns to My Portfolio', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calendar = await _open(prefs);
    await calendar.createBuy(
      stockName: 'ITC Limited',
      symbol: 'itc',
      notes: '',
      day: DateTime(2026, 12, 3),
      frequency: RepeatFrequency.none,
      interval: 1,
      endType: RepeatEnd.forever,
      count: 1,
      untilDate: null,
    );
    await calendar.storeImportedPortfolio(name: 'Growth', buys: [_buy('TCS')]);
    expect(calendar.canDeletePortfolio, isTrue);

    expect(await calendar.deleteSelectedPortfolio(), isNull);
    expect(calendar.selectedPortfolioName, 'My Portfolio');
    expect(calendar.series.single.symbol, 'ITC');
    expect(calendar.portfolios.map((portfolio) => portfolio.name), [
      'My Portfolio',
    ]);
    expect(calendar.canDeletePortfolio, isFalse);
    expect(await calendar.deleteSelectedPortfolio(), isNotNull);

    final again = await _open(prefs);
    expect(again.selectedPortfolioName, 'My Portfolio');
    expect(again.series.single.symbol, 'ITC');
    expect(again.portfolios, hasLength(1));
  });

  test('reset clears the buys and keeps the name', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calendar = await _open(prefs);
    await calendar.storeImportedPortfolio(name: 'Growth', buys: [_buy('ITC')]);
    await calendar.createBuy(
      stockName: 'TCS',
      symbol: 'TCS',
      notes: '',
      day: DateTime(2026, 12, 4),
      frequency: RepeatFrequency.none,
      interval: 1,
      endType: RepeatEnd.forever,
      count: 1,
      untilDate: null,
    );
    expect(calendar.series, hasLength(2));

    expect(await calendar.resetCalendar(), isNull);
    expect(calendar.series, isEmpty);
    expect(calendar.selectedPortfolioName, 'Growth');
    expect(calendar.portfolios.map((portfolio) => portfolio.name), [
      'My Portfolio',
      'Growth',
    ]);
  });

  test('a lump sum portfolio opens on its investment date', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calendar = await _open(prefs);
    final added = calendar.savedBook.add(
      SavedPortfolio(
        id: 'p1',
        name: 'Roadmap',
        strategy: lumpSumAmountPerStock,
        buys: [
          BuySeries(
            id: 'a',
            stockName: 'Alpha',
            symbol: 'AAA',
            notes: '',
            anchorDate: DateTime(2026, 12, 7),
            frequency: RepeatFrequency.none,
            interval: 1,
            endType: RepeatEnd.forever,
            createdAt: DateTime.utc(2026, 12, 6),
            lumpSum: true,
          ),
        ],
      ),
    );
    final restored = PortfolioBook.fromJson(added.toJson());
    expect(restored.portfolios.last.strategy, lumpSumAmountPerStock);

    expect(await calendar.commitPortfolioBook(added), isNull);
    expect(calendar.selected, DateTime(2026, 12, 7));
    expect(
      allocationStrategyCaption(calendar.selectedAllocationStrategy),
      lumpSumInvestedCaption,
    );

    await calendar.selectPortfolio(defaultPortfolioId);
    calendar.select(DateTime(2026, 1, 1));
    await calendar.selectPortfolio('p1');
    expect(calendar.selected, DateTime(2026, 12, 7));
    expect(
      allocationStrategyCaption(calendar.selectedAllocationStrategy),
      lumpSumInvestedCaption,
    );
  });

  testWidgets('import dialog filters names and confirms a replacement', (
    tester,
  ) async {
    String? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await showImportSaveDialog(
                  context,
                  summary: 'Imported 10 buys.',
                  names: const ['My Portfolio', 'abc123', 'abcdef', 'abc@dd'],
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Import and Save'), findsOneWidget);
    expect(find.text('Imported 10 buys.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Show portfolios'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    expect(find.text('abc123'), findsOneWidget);
    expect(find.text('abcdef'), findsOneWidget);
    expect(find.text('abc@dd'), findsOneWidget);
    expect(find.text('My Portfolio'), findsNothing);

    await tester.tap(find.text('abc123'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Replace buys'), findsOneWidget);
    expect(
      find.text('This will replace the buys saved in abc123.'),
      findsOneWidget,
    );

    await tester.tap(find.text('No'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Import and Save'), findsOneWidget);
    expect(saved, isNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Yes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(saved, 'abc123');

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Show portfolios'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Fresh');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Replace buys'), findsNothing);
    expect(saved, 'Fresh');
  });
}
