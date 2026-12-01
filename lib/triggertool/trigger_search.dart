import 'trigger_entry.dart';

/// Substring match on the symbol or the stock name.
///
/// Matching keeps spaces and ignores letter case. Prices, dates, and the
/// words on every row (stop loss, target, trigger) are not searched.
List<TriggerEntry> triggersMatching(List<TriggerEntry> entries, String query) {
  if (query.isEmpty) return entries;
  final needle = query.toLowerCase();
  return [
    for (final entry in entries)
      if (entry.symbol.toLowerCase().contains(needle) ||
          entry.name.toLowerCase().contains(needle))
        entry,
  ];
}
