import 'dart:math';

import '../logic/dates.dart';
import '../models/buy_series.dart';
import 'trigger_entry.dart';

/// Shown once, as the notification title.
String buySignalTitle(String symbol) => 'Buy Signal for ${symbol.trim()}';

String unablePullTitle(String symbol) =>
    'Unable to pull price for ${symbol.trim()}';

String buySignalNote(num triggerPrice) =>
    'Stock buy signal beating trigger price ${formatRupees(triggerPrice)}';

/// Calendar id for the buy created from this trigger. A later pass uses the
/// same id, so a retry does not add a second event.
String triggerBuyId(String triggerId) => 'trigger-$triggerId';

/// A few seconds between failed price pulls. The roll is 0 through 6.
Duration randomRetryDelay([int Function(int max)? next]) {
  final roll = (next ?? Random().nextInt)(7);
  return Duration(seconds: 2 + roll);
}

class TriggerNotice {
  const TriggerNotice({required this.title, required this.body});

  final String title;
  final String body;
}

class TriggerHit {
  const TriggerHit({
    required this.entry,
    required this.buy,
    required this.notice,
  });

  final TriggerEntry entry;
  final BuySeries buy;
  final TriggerNotice notice;
}

class TriggerPass {
  const TriggerPass({required this.hits, required this.failures});

  final List<TriggerHit> hits;

  /// At most one. Later symbols that also fail stay quiet.
  final List<TriggerNotice> failures;
}

/// One clock's walk of the trigger list.
///
/// A price above the trigger price becomes a buy. A price that cannot be
/// read is tried three times. Only the first symbol that still fails is
/// reported. Later failures stay quiet, and a later symbol that beats its
/// trigger is still reported.
Future<TriggerPass> runTriggerPass({
  required List<TriggerEntry> entries,
  required DateTime indiaToday,
  required Future<double?> Function(String symbol) fetchPrice,
  required Future<void> Function() pauseBetweenTries,
  DateTime? createdAt,
}) async {
  final today = dateOnly(indiaToday);
  final stamped = (createdAt ?? DateTime.now()).toUtc();
  final hits = <TriggerHit>[];
  final failures = <TriggerNotice>[];
  var reportedFailure = false;

  for (final entry in entries) {
    if (entry.done) continue;
    if (dateOnly(entry.triggerDate).isAfter(today)) continue;
    final price = await _pull(entry.symbol, fetchPrice, pauseBetweenTries);
    if (price == null) {
      if (!reportedFailure) {
        reportedFailure = true;
        failures.add(
          TriggerNotice(
            title: unablePullTitle(entry.symbol),
            body: entry.name,
          ),
        );
      }
      continue;
    }
    if (price <= entry.triggerPrice) continue;
    final note = buySignalNote(entry.triggerPrice);
    hits.add(
      TriggerHit(
        entry: entry,
        buy: BuySeries(
          id: triggerBuyId(entry.id),
          stockName: entry.name.trim().isEmpty
              ? normalizeSymbol(entry.symbol)
              : entry.name.trim(),
          symbol: entry.symbol,
          notes: note,
          anchorDate: today,
          frequency: RepeatFrequency.none,
          interval: 1,
          endType: RepeatEnd.forever,
          fromTrigger: true,
          triggerPrice: entry.triggerPrice.toDouble(),
          createdAt: stamped,
        ),
        notice: TriggerNotice(title: buySignalTitle(entry.symbol), body: note),
      ),
    );
  }

  return TriggerPass(hits: hits, failures: failures);
}

Future<double?> _pull(
  String symbol,
  Future<double?> Function(String symbol) fetchPrice,
  Future<void> Function() pauseBetweenTries,
) async {
  for (var attempt = 1; attempt <= 3; attempt++) {
    try {
      final price = await fetchPrice(symbol);
      if (price != null && price > 0) return price;
    } catch (_) {}
    if (attempt < 3) await pauseBetweenTries();
  }
  return null;
}
