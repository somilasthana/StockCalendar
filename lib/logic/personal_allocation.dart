import '../data/nse_holidays.dart';
import '../expertpick/expert_scrip.dart';
import '../models/buy_series.dart';
import 'dates.dart';

/// One buy per market day, cycling [stocks] until [end].
///
/// Weekends and published NSE holidays are skipped, so a closed start date
/// moves the first stock to the next open day and the rest follow. Stocks
/// left over when [end] arrives are not placed. An empty [stocks] list places
/// nothing.
List<BuySeries> spreadPersonalAllocation({
  required List<ExpertStock> stocks,
  required DateTime start,
  required DateTime end,
  required String authorName,
  required String publishedDate,
  required String title,
  required DateTime createdAt,
}) {
  if (stocks.isEmpty) return const [];
  final first = dateOnly(start);
  final last = dateOnly(end);
  if (last.isBefore(first)) return const [];
  final note = allocationNote(
    authorName: authorName,
    publishedDate: publishedDate,
    title: title,
  );
  final stamped = createdAt.toUtc();
  final buys = <BuySeries>[];
  var cursor = 0;
  var date = first;
  while (!date.isAfter(last)) {
    if (!isMarketClosed(date)) {
      final stock = stocks[cursor];
      final symbol = normalizeSymbol(stock.code);
      final name = stock.name.trim().isEmpty ? symbol : stock.name.trim();
      buys.add(
        BuySeries(
          id: '${stamped.microsecondsSinceEpoch}_${buys.length}',
          stockName: name,
          symbol: symbol,
          notes: note,
          numberOfShares: 1,
          anchorDate: date,
          frequency: RepeatFrequency.none,
          interval: 1,
          endType: RepeatEnd.forever,
          createdAt: stamped,
        ),
      );
      cursor = (cursor + 1) % stocks.length;
    }
    date = addDays(date, 1);
  }
  return buys;
}

String allocationNote({
  required String authorName,
  required String publishedDate,
  required String title,
}) {
  final published = formatPublishedDate(publishedDate);
  return 'Allocation by ${authorName.trim()} based on YouTube suggestion '
      'published on $published Title ${title.trim()}';
}
