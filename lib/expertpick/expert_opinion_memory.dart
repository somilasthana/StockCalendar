import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/buy_series.dart';
import 'expert_scrip.dart';

const expertOpinionMemoryKey = 'expert_opinion_memory';

/// The scrip and switches last shown on Expert Opinion.
class ExpertOpinionMemory {
  const ExpertOpinionMemory({
    required this.label,
    required this.seenCodes,
    required this.includedCodes,
  });

  final String label;
  final List<String> seenCodes;
  final List<String> includedCodes;
}

ExpertOpinionMemory? readExpertOpinionMemory(SharedPreferences prefs) {
  final raw = prefs.getString(expertOpinionMemoryKey);
  if (raw == null || raw.isEmpty) return null;
  try {
    final json = jsonDecode(raw);
    if (json is! Map) return null;
    final label = json['label'];
    if (label is! String || label.trim().isEmpty) return null;
    return ExpertOpinionMemory(
      label: label,
      seenCodes: _codes(json['seen']),
      includedCodes: _codes(json['included']),
    );
  } catch (_) {
    return null;
  }
}

Future<void> writeExpertOpinionMemory(
  SharedPreferences prefs, {
  required String label,
  required List<ExpertStock> stocks,
  required List<bool> included,
}) {
  final seen = <String>[];
  final on = <String>[];
  for (var index = 0; index < stocks.length; index++) {
    final code = normalizeSymbol(stocks[index].code);
    if (code.isEmpty) continue;
    seen.add(code);
    if (index < included.length && included[index]) on.add(code);
  }
  return prefs.setString(
    expertOpinionMemoryKey,
    jsonEncode({'label': label, 'seen': seen, 'included': on}),
  );
}

/// Switches for [scrip] from the last visit. A stock that was not on that
/// visit stays on.
List<bool> rememberedSwitches(ExpertScrip scrip, ExpertOpinionMemory memory) {
  final seen = memory.seenCodes.toSet();
  final on = memory.includedCodes.toSet();
  return [
    for (final stock in scrip.stocks)
      seen.contains(normalizeSymbol(stock.code))
          ? on.contains(normalizeSymbol(stock.code))
          : true,
  ];
}

List<String> _codes(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String && item.trim().isNotEmpty) normalizeSymbol(item),
  ];
}
