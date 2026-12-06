import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/portfolio_store.dart';
import '../logic/dates.dart';
import '../logic/fixed_amount_plan.dart';
import '../logic/lump_sum_plan.dart';
import '../logic/personal_allocation.dart';
import '../models/buy_series.dart';
import '../models/expert_run.dart';
import '../models/saved_portfolio.dart';
import '../services/notification_service.dart';
import '../services/yahoo_price_service.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import 'expert_scrip.dart';
import 'lump_sum_warning.dart';
import 'personal_range_dialog.dart';

const nothingChosenMessage =
    'Open Expert Opinion and choose the stocks first. Nothing was added.';

/// Copies the switched-on stocks into a personal portfolio named [label].
Future<void> addSelectionToPersonalCalendar(
  BuildContext context, {
  required ExpertScrip scrip,
  required String label,
  required List<bool> included,
  CalendarController? personal,
  String? strategy,
  String? amountLabel,
  Future<Map<String, Map<String, double>>> Function(
    List<ExpertStock> basket,
    DateTime from,
    DateTime to,
  )?
  prices,
  DateTime Function()? clock,
}) async {
  final stocks = [
    for (var index = 0; index < scrip.stocks.length; index++)
      if (index < included.length && included[index]) scrip.stocks[index],
  ];
  if (stocks.isEmpty) {
    await _tell(
      context,
      'Turn on at least one stock. Nothing was added.',
    );
    return;
  }
  if (!context.mounted) return;
  final uid = context.read<AuthController>().uid;
  if (uid == null) {
    await _tell(context, 'Sign in before adding these buys.');
    return;
  }
  if (!context.mounted) return;
  if (isLumpSumStrategy(strategy)) {
    await _addLumpSum(
      context,
      stocks: stocks,
      scrip: scrip,
      label: label,
      personal: personal,
      uid: uid,
      amountLabel: amountLabel,
      strategy: strategy,
      prices: prices,
      clock: clock,
    );
    return;
  }
  final today = indiaDate((clock ?? DateTime.now)().toUtc());
  final range = await showPersonalPortfolioDialog(context, today: today);
  if (range == null || !context.mounted) return;
  final buys = spreadPersonalAllocation(
    stocks: stocks,
    start: range.start,
    end: range.end,
    authorName: scrip.authorName,
    publishedDate: scrip.publishedDate,
    title: scrip.title,
    createdAt: DateTime.now(),
  );
  if (buys.isEmpty) {
    await _tell(
      context,
      'There is no market day from the start date through the end date. '
      'Nothing was added.',
    );
    return;
  }
  if (!context.mounted) return;
  final prefs = await SharedPreferences.getInstance();
  final store = PortfolioStore(prefs);
  final live = _liveBook(personal, uid);
  final base = live ?? store.read(uid) ?? PortfolioBook.initial(const []);
  final match = base.findByName(label);
  if (match != null) {
    if (!context.mounted) return;
    final name = match.name;
    final replace = await showDialog<bool>(
      context: context,
      builder: (context) {
        final plain = Theme.of(context).textTheme.bodyMedium;
        return AlertDialog(
          title: const Text('Replace Personal Calendar Allocation ?'),
          content: Text.rich(
            TextSpan(
              style: plain,
              children: [
                const TextSpan(
                  text: 'This will replace the previous calendar allocation for ',
                ),
                TextSpan(
                  text: name,
                  style: plain?.copyWith(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: '. Do you want to continue ?'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );
    if (replace != true || !context.mounted) return;
  }
  final book = _withPortfolio(
    base: _keepingUnsavedEdits(base, personal, uid, match?.id),
    name: match?.name ?? label,
    id: match?.id,
    buys: buys,
    strategy: strategy,
  );
  final error = await _writeBook(
    prefs: prefs,
    uid: uid,
    book: book,
    personal: personal,
  );
  if (!context.mounted) return;
  if (error != null) {
    await _tell(context, error);
    return;
  }
  await _confirmAdded(context, book.selected.name);
}

Future<void> _addLumpSum(
  BuildContext context, {
  required List<ExpertStock> stocks,
  required ExpertScrip scrip,
  required String label,
  required CalendarController? personal,
  required String uid,
  required String? amountLabel,
  required String? strategy,
  required Future<Map<String, Map<String, double>>> Function(
    List<ExpertStock> basket,
    DateTime from,
    DateTime to,
  )?
  prices,
  required DateTime Function()? clock,
}) async {
  final amount = rupeeAmount(amountLabel ?? '');
  if (amount == null || amount < 1) {
    await _tell(
      context,
      'Choose an amount for $lumpSumAmountPerStock. Nothing was added.',
    );
    return;
  }
  if (!context.mounted) return;
  final now = clock ?? DateTime.now;
  final today = indiaDate(now().toUtc());
  final selected = await showInvestmentDateDialog(context, today: today);
  if (selected == null || !context.mounted) return;
  if (selected.isAfter(today)) {
    final planned = scheduleLumpSum(
      title: scrip.title,
      basket: [
        for (final stock in stocks)
          PlanStock(name: stock.name, code: stock.code),
      ],
      amount: amount,
      selected: selected,
      createdAt: now().toUtc(),
    );
    if (planned.isEmpty) {
      await _tell(context, 'Turn on at least one stock. Nothing was added.');
      return;
    }
    if (!context.mounted) return;
    await _storePersonalBuys(
      context,
      label: label,
      personal: personal,
      uid: uid,
      buys: planned,
      strategy: strategy,
    );
    return;
  }

  final overlay = Overlay.maybeOf(context);
  final entry = overlay == null
      ? null
      : OverlayEntry(
          builder: (_) => const ColoredBox(
            color: Color(0x66000000),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
  if (entry != null) overlay!.insert(entry);
  late final LumpSumPlan plan;
  try {
    final closes = await (prices ?? _downloadCloses)(stocks, selected, today);
    plan = planLumpSum(
      title: scrip.title,
      basket: [
        for (final stock in stocks)
          PlanStock(name: stock.name, code: stock.code),
      ],
      amount: amount,
      selected: selected,
      today: today,
      closes: closes,
      createdAt: now().toUtc(),
    );
  } on PriceLookupException catch (error) {
    if (context.mounted) {
      await _tell(context, '${error.message} Nothing was added.');
    }
    return;
  } catch (_) {
    if (context.mounted) {
      await _tell(
        context,
        'The price service did not respond. Nothing was added.',
      );
    }
    return;
  } finally {
    entry?.remove();
  }
  if (!context.mounted) return;
  if (plan.tooExpensive.isNotEmpty) {
    await showLumpSumPriceWarning(
      context,
      scripTitle: scrip.title,
      stocks: plan.tooExpensive,
    );
    if (!context.mounted) return;
  }
  if (plan.buys.isEmpty) {
    if (plan.unfetched.isNotEmpty || plan.tooExpensive.isEmpty) {
      await _tell(context, describeLumpSum(plan));
    }
    return;
  }

  await _storePersonalBuys(
    context,
    label: label,
    personal: personal,
    uid: uid,
    buys: plan.buys,
    strategy: strategy,
  );
}

Future<void> _storePersonalBuys(
  BuildContext context, {
  required String label,
  required CalendarController? personal,
  required String uid,
  required List<BuySeries> buys,
  required String? strategy,
}) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final store = PortfolioStore(prefs);
  final live = _liveBook(personal, uid);
  final base = live ?? store.read(uid) ?? PortfolioBook.initial(const []);
  final match = base.findByName(label);
  if (match != null) {
    final replace = await _confirmReplace(context, match.name);
    if (replace != true || !context.mounted) return;
  }
  final book = _withPortfolio(
    base: _keepingUnsavedEdits(base, personal, uid, match?.id),
    name: match?.name ?? label,
    id: match?.id,
    buys: buys,
    strategy: strategy,
  );
  final error = await _writeBook(
    prefs: prefs,
    uid: uid,
    book: book,
    personal: personal,
  );
  if (!context.mounted) return;
  if (error != null) {
    await _tell(context, error);
    return;
  }
  await _confirmAdded(context, book.selected.name);
}

Future<Map<String, Map<String, double>>> _downloadCloses(
  List<ExpertStock> basket,
  DateTime from,
  DateTime to,
) async {
  final service = YahooPriceService();
  try {
    final closes = <String, Map<String, double>>{};
    for (final stock in basket) {
      final bars = await service.load(stock.code, from: from, to: to);
      closes[normalizeSymbol(stock.code)] = closesByDate(bars);
    }
    return closes;
  } finally {
    service.close();
  }
}

Future<bool?> _confirmReplace(BuildContext context, String name) {
  final plain = Theme.of(context).textTheme.bodyMedium;
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Replace Personal Calendar Allocation ?'),
      content: Text.rich(
        TextSpan(
          style: plain,
          children: [
            const TextSpan(
              text: 'This will replace the previous calendar allocation for ',
            ),
            TextSpan(
              text: name,
              style: plain?.copyWith(fontWeight: FontWeight.w700),
            ),
            const TextSpan(text: '. Do you want to continue ?'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('No'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Yes'),
        ),
      ],
    ),
  );
}

PortfolioBook? _liveBook(CalendarController? personal, String uid) {
  if (personal == null || !personal.usesPortfolios) return null;
  if (personal.boundUid != uid) return null;
  return personal.savedBook;
}

/// Unsaved edits on a different portfolio are kept. Edits on the portfolio
/// being replaced are dropped, because the warning already said so.
PortfolioBook _keepingUnsavedEdits(
  PortfolioBook base,
  CalendarController? personal,
  String uid,
  String? replacingId,
) {
  if (personal == null || personal.boundUid != uid || !personal.portfolioDirty) {
    return base;
  }
  final id = personal.selectedPortfolioId;
  if (id == null || id == replacingId) return base;
  return PortfolioBook(
    selectedId: base.selectedId,
    portfolios: [
      for (final portfolio in base.portfolios)
        if (portfolio.id == id)
          portfolio.copyWith(buys: [...personal.series])
        else
          portfolio,
    ],
  );
}

PortfolioBook _withPortfolio({
  required PortfolioBook base,
  required String name,
  required String? id,
  required List<BuySeries> buys,
  String? strategy,
}) {
  if (id != null) return base.replace(id, buys, strategy: strategy);
  return base.add(
    SavedPortfolio(
      id: 'p_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      buys: buys,
      strategy: strategy,
    ),
  );
}

Future<String?> _writeBook({
  required SharedPreferences prefs,
  required String uid,
  required PortfolioBook book,
  required CalendarController? personal,
}) {
  if (personal != null &&
      personal.usesPortfolios &&
      personal.boundUid == uid) {
    return personal.commitPortfolioBook(book);
  }
  return _writeStore(prefs, uid, book);
}

Future<String?> _writeStore(
  SharedPreferences prefs,
  String uid,
  PortfolioBook book,
) async {
  try {
    await PortfolioStore(prefs).write(uid, book);
  } catch (_) {
    return 'Could not save these buys.';
  }
  await NotificationService().reschedule(book.allBuys);
  return null;
}

Future<void> _confirmAdded(BuildContext context, String title) {
  if (!context.mounted) return Future<void>.value();
  final plain = Theme.of(context).textTheme.bodyMedium;
  final bold = plain?.copyWith(fontWeight: FontWeight.w700);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text.rich(
        TextSpan(
          style: plain,
          children: [
            const TextSpan(text: 'Add stock recommendation from '),
            TextSpan(text: title, style: bold),
            const TextSpan(
              text: ' to your personal calendar portfolio.\n\n'
                  'In order to see allocation plan go to Personal Calendar select ',
            ),
            TextSpan(text: title),
            const TextSpan(text: ' from the dropdown.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<void> _tell(BuildContext context, String message) {
  if (!context.mounted) return Future<void>.value();
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
