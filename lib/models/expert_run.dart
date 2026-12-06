import '../logic/dates.dart';

/// Saved with an expert simulation so the insight screen can name the scrip
/// and plot the amount chosen on Expert Opinion.
class ExpertRun {
  ExpertRun({
    required this.scripName,
    required this.strategy,
    required this.amount,
    required DateTime published,
  }) : published = dateOnly(published);

  /// Label selected in the Expert's Scrip dropdown.
  final String scripName;

  /// Allocation strategy selected with that scrip.
  final String strategy;

  /// Rupee amount selected in the Amount dropdown.
  final int amount;

  /// First day the simulation may buy.
  final DateTime published;

  String get signature =>
      '$scripName|$strategy|$amount|${formatIsoDate(published)}';

  Map<String, Object> toJson() => {
    'scripName': scripName,
    'strategy': strategy,
    'amount': amount,
    'published': formatIsoDate(published),
  };

  factory ExpertRun.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('The saved plan could not be read.');
    }
    final map = Map<String, dynamic>.from(raw);
    final name = (map['scripName'] as String?)?.trim() ?? '';
    final strategy = (map['strategy'] as String?)?.trim() ?? '';
    final amount = map['amount'];
    final published = map['published'];
    if (name.isEmpty || strategy.isEmpty) {
      throw const FormatException('The saved plan could not be read.');
    }
    if (amount is! int || amount < 1 || published is! String) {
      throw const FormatException('The saved plan could not be read.');
    }
    return ExpertRun(
      scripName: name,
      strategy: strategy,
      amount: amount,
      published: parseIsoDate(published),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExpertRun &&
      other.scripName == scripName &&
      other.strategy == strategy &&
      other.amount == amount &&
      other.published == published;

  @override
  int get hashCode => Object.hash(scripName, strategy, amount, published);
}

const defaultExpertScripName = 'Default Scrip';

const dailyInvestedAmountPerStock = 'Daily Invested Amount per Stock';

/// Label stored on simulations saved before the strategy was renamed.
const legacyFixedStockInvestedAmount = 'Fixed Stock Invested Amount';

const fixedStockInvestedAmount = dailyInvestedAmountPerStock;

const lumpSumAmountPerStock = 'Lump Sum Amount per Stock';

/// Earlier label for the strategy that does not add buys yet.
const legacyFixedTotalAmountPerWeek = 'Fixed Total Amount per Week';

bool isDailyInvestedStrategy(String? strategy) =>
    strategy == dailyInvestedAmountPerStock ||
    strategy == legacyFixedStockInvestedAmount;

bool isLumpSumStrategy(String? strategy) => strategy == lumpSumAmountPerStock;

const dailyInvestedCaption = 'Allocation Strategy: Daily Invested';

const lumpSumInvestedCaption = 'Allocation Strategy: Lumpsum Invested';

/// Short line under Portfolio Choice. Empty when the portfolio was not
/// created from an allocation strategy.
String? allocationStrategyCaption(String? strategy) {
  if (isLumpSumStrategy(strategy)) return lumpSumInvestedCaption;
  if (isDailyInvestedStrategy(strategy)) return dailyInvestedCaption;
  return null;
}

/// Dropdown label for a strategy that may have been saved under an old name.
String? strategyShown(String? strategy) {
  if (strategy == legacyFixedStockInvestedAmount) {
    return dailyInvestedAmountPerStock;
  }
  if (strategy == legacyFixedTotalAmountPerWeek) {
    return lumpSumAmountPerStock;
  }
  return strategy;
}

const expertAmountChoices = [1000, 2000, 5000, 10000, 50000];

const expertAmountLabels = [
  'Rs 1000',
  'Rs 2000',
  'Rs 5000',
  'Rs 10000',
  'Rs 50000',
];

const lumpSumAmountChoices = [10000, 20000, 50000, 100000, 500000];

const lumpSumAmountLabels = [
  'Rs 10000',
  'Rs 20000',
  'Rs 50000',
  'Rs 100000',
  'Rs 500000',
];

List<String> amountLabelsFor(String? strategy) =>
    strategy == lumpSumAmountPerStock ? lumpSumAmountLabels : expertAmountLabels;
