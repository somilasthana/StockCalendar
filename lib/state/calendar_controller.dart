import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/firestore_series_repository.dart';
import '../data/local_series_repository.dart';
import '../data/portfolio_store.dart';
import '../data/series_repository.dart';
import '../logic/dates.dart';
import '../logic/series_edit.dart';
import '../models/buy_series.dart';
import '../models/expert_run.dart';
import '../models/saved_portfolio.dart';
import '../services/notification_service.dart';

enum CalendarView { year, month, week, day }

class CalendarController extends ChangeNotifier {
  CalendarController(this._prefs, this._notifications);

  final SharedPreferences _prefs;
  final NotificationService _notifications;

  SeriesRepository? _repo;
  StreamSubscription<List<BuySeries>>? _sub;
  bool _isolated = false;
  bool _hasBinding = false;
  String? _boundUid;
  bool _boundFirebase = false;
  Future<void>? _bindTask;

  /// Personal calendars keep one working copy per portfolio. Expert and
  /// trigger calendars keep writing straight to their own repository.
  bool _portfoliosActive = false;
  PortfolioBook _book = PortfolioBook.initial(const []);
  late final PortfolioStore _portfolioStore = PortfolioStore(_prefs);

  /// Expert calendar buys come from a scrip. They are not typed in by hand.
  bool get manualBuysLocked => _isolated;

  /// True after the personal calendar has loaded its portfolios.
  bool get usesPortfolios => _portfoliosActive;

  /// Account whose portfolio book is loaded. Null for an expert calendar.
  String? get boundUid => _boundUid;

  /// The saved book, without unsaved edits on the open portfolio.
  PortfolioBook get savedBook => _book;

  List<SavedPortfolio> portfolios = const [];
  String? selectedPortfolioId;

  /// Kept for callers that used to merge unsaved edits. Buys are written
  /// immediately, so this stays false.
  bool portfolioDirty = false;

  /// My Portfolio is the default and cannot be removed.
  bool get canDeletePortfolio =>
      _portfoliosActive &&
      selectedPortfolioId != null &&
      selectedPortfolioId != defaultPortfolioId;

  String get selectedPortfolioName {
    for (final portfolio in portfolios) {
      if (portfolio.id == selectedPortfolioId) return portfolio.name;
    }
    return defaultPortfolioName;
  }

  List<String> get portfolioNames => [
    for (final portfolio in portfolios) portfolio.name,
  ];

  CalendarView view = CalendarView.month;
  DateTime selected = dateOnly(DateTime.now());
  List<BuySeries> series = [];

  /// Scrip name, strategy, and amount last applied on the expert calendar.
  ExpertRun? expertRun;
  bool loading = false;
  String? error;
  String? alertMessage;

  void show(CalendarView next) {
    view = next;
    notifyListeners();
  }

  void goToToday() {
    selected = dateOnly(DateTime.now());
    notifyListeners();
  }

  void select(DateTime day, {CalendarView? open}) {
    selected = dateOnly(day);
    if (open != null) view = open;
    notifyListeners();
  }

  void shift(int direction) {
    switch (view) {
      case CalendarView.month:
        final month = DateTime(selected.year, selected.month + direction, 1);
        selected = clampDate(month.year, month.month, selected.day);
      case CalendarView.week:
        selected = addDays(selected, 7 * direction);
      case CalendarView.day:
        selected = addDays(selected, direction);
      case CalendarView.year:
        selected = clampDate(
          selected.year + direction,
          selected.month,
          selected.day,
        );
    }
    notifyListeners();
  }

  String get title {
    return switch (view) {
      CalendarView.year => '${selected.year}',
      CalendarView.week => weekTitle(selected),
      CalendarView.month || CalendarView.day => monthTitle(selected),
    };
  }

  Future<void> bind({required String? uid, required bool firebase}) {
    if (_hasBinding &&
        !_isolated &&
        _boundUid == uid &&
        _boundFirebase == firebase) {
      return _bindTask ?? Future<void>.value();
    }
    _hasBinding = true;
    _boundUid = uid;
    _boundFirebase = firebase;
    final task = _bind(uid: uid, firebase: firebase);
    _bindTask = task;
    return task;
  }

  Future<void> _bind({required String? uid, required bool firebase}) async {
    await _sub?.cancel();
    _sub = null;
    _repo = null;
    _portfoliosActive = false;
    if (uid == null) {
      series = [];
      portfolios = const [];
      selectedPortfolioId = null;
      portfolioDirty = false;
      _book = PortfolioBook.initial(const []);
      loading = false;
      error = null;
      notifyListeners();
      await _notifications.cancelAll();
      return;
    }

    _repo = firebase
        ? FirestoreSeriesRepository(uid)
        : LocalSeriesRepository(_prefs, uid);
    loading = true;
    error = null;
    notifyListeners();
    try {
      final book = await _loadBook(uid);
      _applyBook(book);
      _portfoliosActive = true;
      loading = false;
      error = null;
      notifyListeners();
      alertMessage = await _notifications.reschedule(_book.allBuys);
      notifyListeners();
    } catch (_) {
      _hasBinding = false;
      _portfoliosActive = false;
      loading = false;
      error = 'Could not load buys.';
      notifyListeners();
    }
  }

  /// Reads the portfolio book. The first time, buys already on the phone
  /// become My Portfolio. A cloud read that fails is not saved, so the next
  /// open can try again.
  Future<PortfolioBook> _loadBook(String uid) async {
    final existing = _portfolioStore.read(uid);
    if (existing != null) return existing;
    final repo = _repo;
    if (repo is LocalSeriesRepository) {
      final book = PortfolioBook.initial(repo.readAll());
      await _portfolioStore.write(uid, book);
      return book;
    }
    final legacy = await repo!.watch().first.timeout(
      const Duration(seconds: 15),
    );
    final book = PortfolioBook.initial(legacy);
    await _portfolioStore.write(uid, book);
    return book;
  }

  void _applyBook(PortfolioBook book) {
    _book = book.normalized();
    portfolios = _book.portfolios;
    selectedPortfolioId = _book.selectedId;
    series = [..._book.selected.buys];
    portfolioDirty = false;
  }

  void dismissAlert() {
    alertMessage = null;
    notifyListeners();
  }

  /// Keeps this calendar off the signed-in buy list and off device alerts.
  Future<void> bindIsolated(SeriesRepository repo) async {
    await _sub?.cancel();
    _isolated = true;
    _portfoliosActive = false;
    _repo = repo;
    loading = false;
    error = null;
    series = [];
    notifyListeners();
    final first = Completer<void>();
    _sub = repo.watch().listen(
      (items) {
        series = items;
        loading = false;
        error = null;
        notifyListeners();
        if (!first.isCompleted) first.complete();
      },
      onError: (Object _) {
        loading = false;
        error = 'Could not load buys.';
        notifyListeners();
        if (!first.isCompleted) first.complete();
      },
    );
    await first.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> refreshAlerts() async {
    if (_isolated) return;
    final buys = _portfoliosActive ? _book.allBuys : series;
    alertMessage = await _notifications.reschedule(buys);
    notifyListeners();
  }

  Future<void> sendTestAlert() => _notifications.showTestAlert();

  Future<String?> createBuy({
    required String stockName,
    required String symbol,
    required String notes,
    required DateTime day,
    required RepeatFrequency frequency,
    required int interval,
    required RepeatEnd endType,
    required int count,
    required DateTime? untilDate,
  }) async {
    final message = validateBuy(
      stockName: stockName,
      symbol: symbol,
      anchor: day,
      frequency: frequency,
      interval: interval,
      endType: endType,
      count: count,
      untilDate: untilDate,
      existing: series,
    );
    if (message != null) return message;
    final item = BuySeries(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      stockName: stockName.trim(),
      symbol: normalizeSymbol(symbol),
      notes: notes.trim(),
      anchorDate: day,
      frequency: frequency,
      interval: frequency == RepeatFrequency.days ? interval : 1,
      endType: frequency == RepeatFrequency.none ? RepeatEnd.forever : endType,
      count: frequency != RepeatFrequency.none && endType == RepeatEnd.count
          ? count
          : null,
      untilDate: frequency != RepeatFrequency.none && endType == RepeatEnd.until
          ? untilDate
          : null,
      createdAt: DateTime.now().toUtc(),
    );
    if (_portfoliosActive) {
      return _persistOpenPortfolio([...series, item]);
    }
    if (_repo == null) return 'Could not save this buy.';
    try {
      await _repo?.saveNew(item);
    } catch (_) {
      return 'Could not save this buy.';
    }
    return null;
  }

  /// A buy signal. The same id is written only once.
  Future<String?> addTriggerBuy(BuySeries item) async {
    final repo = _repo;
    if (repo == null) return 'Could not save this buy.';
    if (series.any((saved) => saved.id == item.id)) return null;
    try {
      await repo.saveNew(item);
    } catch (_) {
      return 'Could not save this buy.';
    }
    return null;
  }

  void setExpertRun(ExpertRun value) {
    expertRun = value;
    notifyListeners();
  }

  /// Removes every buy in the open portfolio. The name stays in the list.
  ///
  /// Expert and trigger calendars still clear their own repository.
  Future<String?> resetCalendar() async {
    if (_portfoliosActive) {
      final id = selectedPortfolioId;
      final uid = _boundUid;
      if (id == null || uid == null) return 'Could not reset the calendar.';
      final book = _book.replace(id, const []);
      try {
        await _portfolioStore.write(uid, book);
      } catch (_) {
        return 'Could not reset the calendar.';
      }
      _applyBook(book);
      notifyListeners();
      alertMessage = await _notifications.reschedule(_book.allBuys);
      notifyListeners();
      return null;
    }
    final repo = _repo;
    if (repo == null) return 'Could not reset the calendar.';
    try {
      expertRun = null;
      await repo.clearAll();
      if (!_isolated) await _notifications.cancelAll();
    } catch (_) {
      return 'Could not reset the calendar.';
    }
    return null;
  }

  /// Writes [buys] into the open portfolio and refreshes its alerts.
  Future<String?> _persistOpenPortfolio(List<BuySeries> buys) async {
    final id = selectedPortfolioId;
    final uid = _boundUid;
    if (!_portfoliosActive || id == null || uid == null) {
      return 'Choose a portfolio.';
    }
    final book = _book.replace(id, buys);
    try {
      await _portfolioStore.write(uid, book);
    } catch (_) {
      return 'Could not save this buy.';
    }
    _applyBook(book);
    alertMessage = await _notifications.reschedule(_book.allBuys);
    notifyListeners();
    return null;
  }

  /// Removes the open portfolio and every buy on its calendar.
  ///
  /// My Portfolio stays. The calendar then shows My Portfolio when it remains.
  Future<String?> deleteSelectedPortfolio() async {
    final id = selectedPortfolioId;
    final uid = _boundUid;
    if (!_portfoliosActive || id == null || uid == null) {
      return 'Could not delete this portfolio.';
    }
    if (id == defaultPortfolioId) return 'My Portfolio stays on this phone.';
    final book = _book.remove(id);
    try {
      await _portfolioStore.write(uid, book);
    } catch (_) {
      return 'Could not delete this portfolio.';
    }
    _applyBook(book);
    alertMessage = await _notifications.reschedule(_book.allBuys);
    notifyListeners();
    return null;
  }

  /// Stores [book] and shows the portfolio it selects.
  Future<String?> commitPortfolioBook(PortfolioBook book) async {
    final uid = _boundUid;
    if (!_portfoliosActive || uid == null) {
      return 'Could not save these buys.';
    }
    try {
      await _portfolioStore.write(uid, book);
    } catch (_) {
      return 'Could not save these buys.';
    }
    _applyBook(book);
    _showLumpSumDate();
    alertMessage = await _notifications.reschedule(_book.allBuys);
    notifyListeners();
    return null;
  }

  /// Loads a saved portfolio. Unsaved edits must be settled by the caller.
  Future<void> selectPortfolio(String id) async {
    final uid = _boundUid;
    if (!_portfoliosActive || uid == null || id == selectedPortfolioId) return;
    final book = _book.select(id);
    await _portfolioStore.write(uid, book);
    _applyBook(book);
    _showLumpSumDate();
    notifyListeners();
  }

  /// A lump-sum portfolio opens on the day its stocks were placed.
  void _showLumpSumDate() {
    if (!isLumpSumStrategy(_book.selected.strategy)) return;
    DateTime? day;
    for (final buy in _book.selected.buys) {
      if (!buy.lumpSum) continue;
      final date = dateOnly(buy.anchorDate);
      if (day == null || date.isBefore(day)) day = date;
    }
    if (day != null) selected = day;
  }

  String? get selectedAllocationStrategy {
    if (!_portfoliosActive) return null;
    return _book.selected.strategy;
  }

  /// Creates a portfolio or replaces the buys of one that already has this name.
  Future<String?> storeImportedPortfolio({
    required String name,
    required List<BuySeries> buys,
  }) async {
    final uid = _boundUid;
    if (!_portfoliosActive || uid == null) return 'Could not save these buys.';
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Enter a portfolio name.';
    final stored = [...buys];
    final match = _book.findByName(trimmed);
    final PortfolioBook book;
    if (match != null) {
      book = _book.replace(match.id, stored);
    } else {
      book = _book.add(
        SavedPortfolio(
          id: 'p_${DateTime.now().microsecondsSinceEpoch}',
          name: trimmed,
          buys: stored,
        ),
      );
    }
    try {
      await _portfolioStore.write(uid, book);
    } catch (_) {
      return 'Could not save these buys.';
    }
    _applyBook(book);
    alertMessage = await _notifications.reschedule(_book.allBuys);
    notifyListeners();
    return null;
  }

  /// Replaces every buy. Used by the expert simulation, which owns the calendar.
  Future<String?> replaceBuys(List<BuySeries> items) async {
    final repo = _repo;
    if (repo == null) return 'Could not save these buys.';
    try {
      await repo.replaceAll(items);
    } catch (_) {
      return 'Could not save these buys.';
    }
    return null;
  }

  /// Appends imported buys in one write. Buys already on the phone stay.
  Future<String?> saveImported(List<BuySeries> items) async {
    if (items.isEmpty) return null;
    final repo = _repo;
    if (repo == null) return 'Could not save these buys.';
    try {
      await repo.saveMany(items);
    } catch (_) {
      return 'Could not save these buys.';
    }
    return null;
  }

  Future<String?> updateBuy({
    required BuySeries series,
    required DateTime day,
    required String stockName,
    required String symbol,
    required String notes,
  }) async {
    final message = validateBuy(
      stockName: stockName,
      symbol: symbol,
      anchor: day,
      frequency: series.frequency,
      interval: series.interval,
      endType: series.endType,
      count: series.count ?? 1,
      untilDate: series.untilDate,
      existing: this.series,
      ignoreSeriesId: series.id,
    );
    if (message != null) return message;
    final change = editFromDate(
      series: series,
      day: day,
      stockName: stockName,
      symbol: symbol,
      notes: notes,
      newId: DateTime.now().microsecondsSinceEpoch.toString(),
    );
    if (_portfoliosActive) {
      return _persistOpenPortfolio(
        applySeriesChange(this.series, series.id, change),
      );
    }
    try {
      await _repo?.apply(series.id, change);
    } catch (_) {
      return 'Could not save this buy.';
    }
    return null;
  }

  /// Drops the buy series for these ids. Used when a Trigger Scrip is deleted.
  Future<void> removeSeriesByIds(Iterable<String> ids) async {
    final drop = ids.toSet();
    if (drop.isEmpty) return;
    final repo = _repo;
    if (repo == null || _portfoliosActive) return;
    final kept = [
      for (final item in series)
        if (!drop.contains(item.id)) item,
    ];
    if (kept.length == series.length) return;
    await repo.replaceAll(kept);
  }

  Future<void> deleteBuy(BuySeries series, DateTime day) async {
    final change = deleteFromDate(series, day);
    if (_portfoliosActive) {
      await _persistOpenPortfolio(
        applySeriesChange(this.series, series.id, change),
      );
      return;
    }
    await _repo?.apply(series.id, change);
  }
}
