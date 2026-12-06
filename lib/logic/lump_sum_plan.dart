import '../models/buy_series.dart';
import '../models/daily_bar.dart';
import 'dates.dart';
import 'fixed_amount_plan.dart';

/// One lump-sum purchase for each stock that had a usable close.
class LumpSumPlan {
  const LumpSumPlan({
    this.buys = const [],
    this.tooExpensive = const [],
    this.unfetched = const [],
  });

  final List<BuySeries> buys;

  /// First available close was above the lump sum. Those stocks are left out.
  final List<PlanStock> tooExpensive;

  /// No positive close from the chosen date through today.
  final List<PlanStock> unfetched;
}

/// Whole shares the lump sum can buy at [price]. A dearer close buys none.
int lumpSumShares(int amount, double price) {
  if (amount < 1 || price <= 0) return 0;
  return (amount / price).floor();
}

/// Positive closes keyed by `yyyy-MM-dd`.
Map<String, double> closesByDate(List<DailyBar> bars) {
  final prices = <String, double>{};
  for (final bar in bars) {
    final close = bar.close;
    if (close == null || close <= 0) continue;
    prices[formatIsoDate(bar.date)] = close;
  }
  return prices;
}

/// Buys each stock once, on the chosen date or the next weekday that has a close.
///
/// A stock with no close that day walks forward on its own, through [today],
/// and does not move the other stocks. The first close at or under [amount]
/// buys `amount ~/ close` shares. A dearer close drops that stock. The rupees
/// spent are the shares times that close. The unused remainder of [amount]
/// is not invested.
LumpSumPlan planLumpSum({
  required String title,
  required List<PlanStock> basket,
  required int amount,
  required DateTime selected,
  required DateTime today,
  required Map<String, Map<String, double>> closes,
  required DateTime createdAt,
}) {
  if (basket.isEmpty || amount < 1) {
    return const LumpSumPlan();
  }
  final buys = <BuySeries>[];
  final tooExpensive = <PlanStock>[];
  final unfetched = <PlanStock>[];
  final start = dateOnly(selected);
  final last = dateOnly(today);
  final stamped = createdAt.toUtc();

  for (final stock in basket) {
    final placed = _place(
      stock: stock,
      amount: amount,
      start: start,
      last: last,
      closes: closes,
    );
    if (placed == null) {
      unfetched.add(stock);
      continue;
    }
    if (placed.shares < 1) {
      tooExpensive.add(stock);
      continue;
    }
    buys.add(
      BuySeries(
        id: '${stamped.microsecondsSinceEpoch}_${buys.length}',
        stockName: stock.name.trim().isEmpty
            ? normalizeSymbol(stock.code)
            : stock.name.trim(),
        symbol: stock.code,
        notes: fixedAmountNote(title, placed.shares),
        numberOfShares: placed.shares,
        anchorDate: placed.date,
        frequency: RepeatFrequency.none,
        interval: 1,
        endType: RepeatEnd.forever,
        createdAt: stamped,
        lumpSum: true,
      ),
    );
  }

  return LumpSumPlan(
    buys: buys,
    tooExpensive: tooExpensive,
    unfetched: unfetched,
  );
}

/// One buy per stock on [selected], before a closing price exists.
///
/// The share count stays at 1. Days after today stay off the dashboard,
/// and the personal calendar shows every stock on the chosen date.
List<BuySeries> scheduleLumpSum({
  required String title,
  required List<PlanStock> basket,
  required int amount,
  required DateTime selected,
  required DateTime createdAt,
}) {
  if (basket.isEmpty || amount < 1) return const [];
  final stamped = createdAt.toUtc();
  final day = dateOnly(selected);
  final name = title.trim().isEmpty ? 'Default Scrip' : title.trim();
  final note = 'Lump sum of Rs $amount from Expert Scrip $name';
  final buys = <BuySeries>[];
  for (final stock in basket) {
    final symbol = normalizeSymbol(stock.code);
    if (symbol.isEmpty) continue;
    final stockName = stock.name.trim().isEmpty ? symbol : stock.name.trim();
    buys.add(
      BuySeries(
        id: '${stamped.microsecondsSinceEpoch}_${buys.length}',
        stockName: stockName,
        symbol: stock.code,
        notes: note,
        numberOfShares: 1,
        anchorDate: day,
        frequency: RepeatFrequency.none,
        interval: 1,
        endType: RepeatEnd.forever,
        createdAt: stamped,
        lumpSum: true,
      ),
    );
  }
  return buys;
}

String describeLumpSum(LumpSumPlan plan) {
  if (plan.buys.isEmpty) {
    final dropped = _unfetchedSentence(plan.unfetched);
    if (dropped.isEmpty) {
      return 'No closing prices were found. The calendar was left unchanged.';
    }
    return '$dropped The calendar was left unchanged.';
  }
  final buffer = StringBuffer();
  final count = plan.buys.length;
  final noun = count == 1 ? 'buy' : 'buys';
  buffer.write('Added $count $noun.');
  final dropped = _unfetchedSentence(plan.unfetched);
  if (dropped.isNotEmpty) {
    buffer.writeln();
    buffer.write(dropped);
  }
  return buffer.toString();
}

/// Name shown in the price warning. The company name, or the code when unnamed.
String lumpSumStockName(PlanStock stock) {
  final name = stock.name.trim();
  if (name.isNotEmpty) return name;
  return normalizeSymbol(stock.code);
}

class _Placement {
  const _Placement({required this.date, required this.shares});

  final DateTime date;
  final int shares;
}

_Placement? _place({
  required PlanStock stock,
  required int amount,
  required DateTime start,
  required DateTime last,
  required Map<String, Map<String, double>> closes,
}) {
  var date = start;
  while (!date.isAfter(last)) {
    if (!isWeekend(date)) {
      final price = _close(closes, stock.code, formatIsoDate(date));
      if (price != null) {
        return _Placement(date: date, shares: lumpSumShares(amount, price));
      }
    }
    date = addDays(date, 1);
  }
  return null;
}

double? _close(
  Map<String, Map<String, double>> closes,
  String code,
  String iso,
) {
  final price = closes[normalizeSymbol(code)]?[iso];
  if (price == null || price <= 0) return null;
  return price;
}

String _unfetchedSentence(List<PlanStock> stocks) {
  if (stocks.isEmpty) return '';
  final named = stocks.map(lumpSumStockName).join(', ');
  if (stocks.length == 1) {
    return 'Could not fetch data for $named, dropping it from the analysis. '
        "It won't be added to the calendar.";
  }
  return 'Could not fetch data for $named, dropping them from the analysis. '
      "They won't be added to the calendar.";
}
