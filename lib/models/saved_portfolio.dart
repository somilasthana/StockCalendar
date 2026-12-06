import 'buy_series.dart';

/// The portfolio that is always on the phone. Past buys are moved here.
const defaultPortfolioId = 'my-portfolio';
const defaultPortfolioName = 'My Portfolio';

/// Comparison key for a portfolio name. Capitals and end spaces do not matter.
String portfolioMatchKey(String name) => name.trim().toLowerCase();

/// The saved name that matches [typed], or null when the text is a new name.
String? matchedPortfolioName(List<String> names, String typed) {
  final key = portfolioMatchKey(typed);
  if (key.isEmpty) return null;
  for (final name in names) {
    if (portfolioMatchKey(name) == key) return name;
  }
  return null;
}

/// Names that contain [query]. An empty query returns every name.
List<String> filterPortfolioNames(List<String> names, String query) {
  final key = query.trim().toLowerCase();
  if (key.isEmpty) return [...names];
  return [
    for (final name in names)
      if (name.toLowerCase().contains(key)) name,
  ];
}

/// One named set of calendar buys.
class SavedPortfolio {
  const SavedPortfolio({
    required this.id,
    required this.name,
    required this.buys,
    this.strategy,
  });

  final String id;
  final String name;
  final List<BuySeries> buys;

  /// Allocation strategy used when these buys were added from Expert Opinion.
  ///
  /// Manual portfolios leave this empty.
  final String? strategy;

  bool get isDefault => id == defaultPortfolioId;

  SavedPortfolio copyWith({
    String? id,
    String? name,
    List<BuySeries>? buys,
    String? strategy,
  }) {
    return SavedPortfolio(
      id: id ?? this.id,
      name: name ?? this.name,
      buys: buys ?? this.buys,
      strategy: strategy ?? this.strategy,
    );
  }

  Map<String, dynamic> toJson() {
    final savedStrategy = strategy;
    return {
      'id': id,
      'name': name,
      if (savedStrategy != null && savedStrategy.isNotEmpty)
        'strategy': savedStrategy,
      'buys': [
        for (final buy in buys) {'id': buy.id, ...buy.toJson()},
      ],
    };
  }

  factory SavedPortfolio.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('portfolio');
    final map = Map<String, dynamic>.from(raw);
    final id = map['id'];
    final name = map['name'];
    if (id is! String || id.isEmpty || name is! String) {
      throw const FormatException('portfolio');
    }
    final buys = <BuySeries>[];
    final listed = map['buys'];
    if (listed is List) {
      for (final item in listed) {
        if (item is! Map) continue;
        final buy = Map<String, dynamic>.from(item);
        final buyId = buy.remove('id');
        if (buyId is! String || buyId.isEmpty) continue;
        buys.add(BuySeries.fromJson(buyId, buy));
      }
    }
    final savedStrategy = map['strategy'];
    return SavedPortfolio(
      id: id,
      name: name,
      buys: buys,
      strategy: savedStrategy is String && savedStrategy.trim().isNotEmpty
          ? savedStrategy.trim()
          : null,
    );
  }
}

/// Every portfolio on this phone, and the one last shown on the calendar.
class PortfolioBook {
  const PortfolioBook({required this.selectedId, required this.portfolios});

  final String selectedId;
  final List<SavedPortfolio> portfolios;

  factory PortfolioBook.initial(List<BuySeries> legacy) {
    return PortfolioBook(
      selectedId: defaultPortfolioId,
      portfolios: [
        SavedPortfolio(
          id: defaultPortfolioId,
          name: defaultPortfolioName,
          buys: legacy,
        ),
      ],
    );
  }

  SavedPortfolio get selected {
    for (final portfolio in portfolios) {
      if (portfolio.id == selectedId) return portfolio;
    }
    return portfolios.first;
  }

  List<BuySeries> get allBuys => [
    for (final portfolio in portfolios) ...portfolio.buys,
  ];

  List<String> get names => [
    for (final portfolio in portfolios) portfolio.name,
  ];

  SavedPortfolio? findByName(String name) {
    final key = portfolioMatchKey(name);
    if (key.isEmpty) return null;
    for (final portfolio in portfolios) {
      if (portfolioMatchKey(portfolio.name) == key) return portfolio;
    }
    return null;
  }

  /// My Portfolio is always present and listed first. A missing selection
  /// falls back to it.
  PortfolioBook normalized() {
    SavedPortfolio? fallback;
    final others = <SavedPortfolio>[];
    for (final portfolio in portfolios) {
      if (portfolio.id == defaultPortfolioId) {
        final name = portfolio.name.trim().isEmpty
            ? defaultPortfolioName
            : portfolio.name;
        fallback ??= portfolio.copyWith(name: name);
      } else if (portfolio.name.trim().isNotEmpty) {
        others.add(portfolio);
      }
    }
    final next = [
      fallback ??
          const SavedPortfolio(
            id: defaultPortfolioId,
            name: defaultPortfolioName,
            buys: [],
          ),
      ...others,
    ];
    final selected = next.any((portfolio) => portfolio.id == selectedId)
        ? selectedId
        : defaultPortfolioId;
    return PortfolioBook(selectedId: selected, portfolios: next);
  }

  PortfolioBook select(String id) {
    return PortfolioBook(selectedId: id, portfolios: portfolios).normalized();
  }

  PortfolioBook replace(String id, List<BuySeries> buys, {String? strategy}) {
    return PortfolioBook(
      selectedId: id,
      portfolios: [
        for (final portfolio in portfolios)
          if (portfolio.id == id)
            portfolio.copyWith(buys: buys, strategy: strategy)
          else
            portfolio,
      ],
    ).normalized();
  }

  PortfolioBook add(SavedPortfolio portfolio) {
    return PortfolioBook(
      selectedId: portfolio.id,
      portfolios: [...portfolios, portfolio],
    ).normalized();
  }

  /// Drops one portfolio and shows My Portfolio when it is still in the list.
  PortfolioBook remove(String id) {
    return PortfolioBook(
      selectedId: defaultPortfolioId,
      portfolios: [
        for (final portfolio in portfolios)
          if (portfolio.id != id) portfolio,
      ],
    ).normalized();
  }

  Map<String, dynamic> toJson() {
    final book = normalized();
    return {
      'selectedId': book.selectedId,
      'portfolios': [
        for (final portfolio in book.portfolios) portfolio.toJson(),
      ],
    };
  }

  factory PortfolioBook.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('portfolio book');
    final listed = raw['portfolios'];
    if (listed is! List) throw const FormatException('portfolio book');
    final selected = raw['selectedId'];
    return PortfolioBook(
      selectedId: selected is String ? selected : defaultPortfolioId,
      portfolios: [for (final item in listed) SavedPortfolio.fromJson(item)],
    ).normalized();
  }
}
