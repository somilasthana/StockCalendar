import 'package:flutter_test/flutter_test.dart';
import 'package:stock_calendar/logic/dates.dart';
import 'package:stock_calendar/logic/fixed_amount_plan.dart';
import 'package:stock_calendar/logic/lump_sum_plan.dart';
import 'package:stock_calendar/logic/lump_sum_worth.dart';
import 'package:stock_calendar/models/buy_series.dart';
import 'package:stock_calendar/models/daily_bar.dart';
import 'package:stock_calendar/logic/recurrence.dart';

void main() {
  final created = DateTime.utc(2026, 11, 23, 4);

  PlanStock stock(String name, String code) => PlanStock(name: name, code: code);

  test('whole shares use the close and leave the unused rupees unspent', () {
    expect(lumpSumShares(10000, 6000), 1);
    expect(lumpSumShares(10000, 4000), 2);
    expect(lumpSumShares(10000, 10000), 1);
    expect(lumpSumShares(10000, 11000), 0);
  });

  test('a future date keeps every stock on the chosen day', () {
    final buys = scheduleLumpSum(
      title: 'Roadmap',
      basket: [stock('Alpha Ltd', 'AAA'), stock('Beta Ltd', 'BBB')],
      amount: 10000,
      selected: DateTime(2026, 12, 7),
      createdAt: created,
    );

    expect(buys, hasLength(2));
    expect(buys.every((buy) => buy.lumpSum), isTrue);
    expect(
      buys.map((buy) => '${formatIsoDate(buy.anchorDate)} ${buy.symbol}'),
      ['2026-12-07 AAA', '2026-12-07 BBB'],
    );
    expect(buys.every((buy) => buy.numberOfShares == 1), isTrue);
    expect(buys.first.notes, contains('Rs 10000'));
    expect(buys.first.notes, contains('Roadmap'));
  });

  test('each stock walks to its own next weekday close', () {
    final plan = planLumpSum(
      title: 'Roadmap',
      basket: [stock('Alpha Ltd', 'AAA'), stock('Beta Ltd', 'BBB')],
      amount: 10000,
      selected: DateTime(2026, 11, 20),
      today: DateTime(2026, 11, 23),
      closes: {
        'AAA': {'2026-11-20': 6000},
        'BBB': {'2026-11-23': 4000},
      },
      createdAt: created,
    );

    expect(plan.tooExpensive, isEmpty);
    expect(plan.unfetched, isEmpty);
    expect(
      plan.buys.map(
        (buy) =>
            '${formatIsoDate(buy.anchorDate)} ${buy.symbol} ${buy.numberOfShares}',
      ),
      ['2026-11-20 AAA 1', '2026-11-23 BBB 2'],
    );
    expect(plan.buys.every((buy) => buy.lumpSum), isTrue);
    expect(plan.buys.every((buy) => buy.frequency == RepeatFrequency.none), isTrue);
    expect(
      plan.buys.first.notes,
      'Based on Expert Scrip Roadmap we bought 1 from the market at the closing price',
    );
    expect(describeLumpSum(plan), 'Added 2 buys.');
  });

  test('a weekend choice uses the next weekday that has a close', () {
    final plan = planLumpSum(
      title: 'Roadmap',
      basket: [stock('Alpha Ltd', 'AAA')],
      amount: 10000,
      selected: DateTime(2026, 11, 21),
      today: DateTime(2026, 11, 23),
      closes: {
        'AAA': {'2026-11-23': 5000},
      },
      createdAt: created,
    );

    expect(formatIsoDate(plan.buys.single.anchorDate), '2026-11-23');
    expect(plan.buys.single.numberOfShares, 2);
  });

  test('a dearer close is dropped and a missing close is reported', () {
    final plan = planLumpSum(
      title: 'Roadmap',
      basket: [
        stock('Costly Ltd', 'CCC'),
        stock('Quiet Ltd', 'QQQ'),
      ],
      amount: 10000,
      selected: DateTime(2026, 11, 20),
      today: DateTime(2026, 11, 23),
      closes: {
        'CCC': {'2026-11-20': 11000},
      },
      createdAt: created,
    );

    expect(plan.buys, isEmpty);
    expect(plan.tooExpensive.single.code, 'CCC');
    expect(lumpSumStockName(plan.tooExpensive.single), 'Costly Ltd');
    expect(plan.unfetched.single.code, 'QQQ');
    expect(describeLumpSum(plan), contains('Quiet Ltd'));
    expect(describeLumpSum(plan), contains('left unchanged'));
  });

  test('the saved flag survives a reload', () {
    final buy = BuySeries(
      id: '1',
      stockName: 'Alpha Ltd',
      symbol: 'AAA',
      notes: 'note',
      anchorDate: DateTime(2026, 11, 20),
      frequency: RepeatFrequency.none,
      interval: 1,
      endType: RepeatEnd.forever,
      createdAt: created,
      numberOfShares: 1,
      lumpSum: true,
    );
    final restored = BuySeries.fromJson('1', buy.toJson());
    expect(restored.lumpSum, isTrue);
    expect(restored.numberOfShares, 1);
  });

  test('worth is a flat spend and a straight line to today', () {
    final buys = [
      DayBuy(
        date: DateTime(2026, 11, 16),
        series: _buy('AAA', 'Alpha', DateTime(2026, 11, 16), 1),
      ),
      DayBuy(
        date: DateTime(2026, 11, 17),
        series: _buy('BBB', 'Beta', DateTime(2026, 11, 17), 2),
      ),
    ];
    final points = lumpSumWorthSeries(
      buys: buys,
      prices: {
        'AAA': [
          _bar(DateTime(2026, 11, 16), 6000),
          _bar(DateTime(2026, 11, 18), 7000),
        ],
        'BBB': [
          _bar(DateTime(2026, 11, 17), 4000),
          _bar(DateTime(2026, 11, 18), 4500),
        ],
      },
      today: DateTime(2026, 11, 18),
    );

    expect(points, hasLength(2));
    expect(formatIsoDate(points.first.date), '2026-11-16');
    expect(points.first.invested, 14000);
    expect(points.first.worth, 14000);
    expect(formatIsoDate(points.last.date), '2026-11-18');
    expect(points.last.invested, 14000);
    expect(points.last.worth, 16000);
  });

  test('a weekend valuation uses the previous weekday', () {
    final points = lumpSumWorthSeries(
      buys: [
        DayBuy(
          date: DateTime(2026, 11, 20),
          series: _buy('AAA', 'Alpha', DateTime(2026, 11, 20), 1),
        ),
      ],
      prices: {
        'AAA': [_bar(DateTime(2026, 11, 20), 6000)],
      },
      today: DateTime(2026, 11, 21),
    );

    expect(points, hasLength(1));
    expect(points.single.invested, 6000);
    expect(points.single.worth, 6000);
    expect(formatIsoDate(points.single.date), '2026-11-20');
  });
}

BuySeries _buy(String symbol, String name, DateTime date, int shares) {
  return BuySeries(
    id: symbol,
    stockName: name,
    symbol: symbol,
    notes: 'note',
    anchorDate: date,
    frequency: RepeatFrequency.none,
    interval: 1,
    endType: RepeatEnd.forever,
    createdAt: DateTime.utc(2026, 11, 23),
    numberOfShares: shares,
    lumpSum: true,
  );
}

DailyBar _bar(DateTime date, double close) {
  return DailyBar(date: date, close: close);
}
