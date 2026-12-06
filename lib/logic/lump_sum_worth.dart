import '../models/daily_bar.dart';
import 'dashboard_metrics.dart';
import 'dates.dart';
import 'recurrence.dart';

/// Last weekday on or before [today]. Saturday and Sunday use the Friday before.
DateTime lumpSumValuationDate(DateTime today) {
  var date = dateOnly(today);
  while (isWeekend(date)) {
    date = addDays(date, -1);
  }
  return date;
}

/// Two-point portfolio worth for a lump-sum buy.
///
/// Invested is the rupees actually spent: shares times the close on each
/// buy date. It stays flat. Worth starts at that same spent amount on the
/// earliest buy, and ends at today's value, current close times shares.
/// Days between those two dates are not marked to market.
///
/// A stock with no purchase close, or no close on or before the valuation
/// date, is left out of both lines.
List<WorthPoint> lumpSumWorthSeries({
  required List<DayBuy> buys,
  required Map<String, List<DailyBar>> prices,
  required DateTime today,
}) {
  if (buys.isEmpty) return const [];
  final end = lumpSumValuationDate(today);
  var spent = 0.0;
  var current = 0.0;
  DateTime? start;
  var priced = 0;

  final bySymbol = <String, List<DayBuy>>{};
  for (final buy in buys) {
    bySymbol.putIfAbsent(buy.series.symbol, () => []).add(buy);
  }

  for (final entry in bySymbol.entries) {
    final bars = prices[entry.key];
    var symbolSpent = 0.0;
    var shares = 0;
    DateTime? first;
    for (final buy in entry.value) {
      final price = exactDayPrice(bars, buy.date);
      if (price == null) continue;
      final count = buy.series.numberOfShares < 1
          ? 1
          : buy.series.numberOfShares;
      symbolSpent += price * count;
      shares += count;
      final date = dateOnly(buy.date);
      if (first == null || date.isBefore(first)) first = date;
    }
    if (shares < 1 || first == null) continue;
    final mark = priceOnOrBefore(bars ?? const [], end);
    final latest = mark == null ? null : quotedPrice(mark);
    if (latest == null) continue;
    spent += symbolSpent;
    current += latest * shares;
    priced++;
    final opened = start;
    if (opened == null || first.isBefore(opened)) start = first;
  }

  if (priced == 0 || start == null) return const [];
  if (!end.isAfter(start)) {
    return [WorthPoint(date: start, invested: spent, worth: current)];
  }
  return [
    WorthPoint(date: start, invested: spent, worth: spent),
    WorthPoint(date: end, invested: spent, worth: current),
  ];
}
