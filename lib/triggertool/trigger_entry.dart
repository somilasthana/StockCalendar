import '../logic/dates.dart';

/// Dropdown label for the weekday price checks.
const marketCheckFrequency = 'Every 2hrs';

/// One buy trigger. The same symbol or name may appear more than once.
class TriggerEntry {
  const TriggerEntry({
    required this.id,
    required this.symbol,
    required this.name,
    required this.stopLoss,
    required this.targetPrice,
    required this.triggerPrice,
    required this.triggerDate,
    this.scrip = '',
    this.checkFrequency = marketCheckFrequency,
    this.done = false,
  });

  final String id;
  final String symbol;

  /// Kept for search and the detail sheet. The list shows [symbol] only.
  final String name;

  /// Category chosen as Trigger Scrip. Blank triggers appear only under All.
  final String scrip;
  final num stopLoss;
  final num targetPrice;
  final num triggerPrice;
  final DateTime triggerDate;
  final String checkFrequency;

  /// A buy signal was added. Checking stops until the trigger is edited.
  final bool done;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'symbol': symbol,
      'name': name,
      if (scrip.trim().isNotEmpty) 'scrip': scrip.trim(),
      'stopLoss': stopLoss,
      'targetPrice': targetPrice,
      'triggerPrice': triggerPrice,
      'triggerDate': formatIsoDate(triggerDate),
      'checkFrequency': checkFrequency,
      'done': done,
    };
  }

  TriggerEntry copyWith({bool? done, String? scrip}) {
    return TriggerEntry(
      id: id,
      symbol: symbol,
      name: name,
      stopLoss: stopLoss,
      targetPrice: targetPrice,
      triggerPrice: triggerPrice,
      triggerDate: triggerDate,
      scrip: scrip ?? this.scrip,
      checkFrequency: checkFrequency,
      done: done ?? this.done,
    );
  }

  factory TriggerEntry.fromJson(Map<String, dynamic> json) {
    return TriggerEntry(
      id: json['id'] as String,
      symbol: json['symbol'] as String,
      name: json['name'] as String,
      scrip: _scripFromJson(json['scrip']),
      stopLoss: json['stopLoss'] as num,
      targetPrice: json['targetPrice'] as num,
      triggerPrice: json['triggerPrice'] as num,
      triggerDate: parseIsoDate(json['triggerDate'] as String),
      checkFrequency: json['checkFrequency'] as String? ?? marketCheckFrequency,
      done: json['done'] == true,
    );
  }

  String get stopLossLabel => 'Stop Loss: ${formatRupees(stopLoss)}';
  String get targetLabel => 'Target Price: ${formatRupees(targetPrice)}';
  String get triggerPriceLabel =>
      'Trigger Price: ${formatRupees(triggerPrice)}';
  String get triggerDateLabel =>
      'Trigger Date: ${formatTriggerDate(triggerDate)}';

  /// The single line under the symbol on the list.
  String get summary =>
      '$stopLossLabel, $targetLabel, $triggerPriceLabel, $triggerDateLabel';
}

String _scripFromJson(Object? raw) {
  if (raw is! String) return '';
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'all') return '';
  return trimmed;
}

String formatRupees(num amount) => 'Rs ${triggerPriceField(amount)}';

/// The number typed into Stop Loss, Target Price, and Trigger Price.
String triggerPriceField(num amount) {
  if (amount == amount.roundToDouble()) return amount.toInt().toString();
  return amount.toString();
}

/// A price greater than zero, or null when the text is empty or not a price.
num? parseTriggerPrice(String text) {
  final value = num.tryParse(text.trim().replaceAll(',', ''));
  if (value == null || value <= 0) return null;
  return value;
}

/// `DD/MM/YYYY`.
String formatTriggerDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
