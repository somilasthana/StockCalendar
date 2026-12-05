import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/portfolio_store.dart';
import '../logic/dates.dart';
import '../logic/personal_allocation.dart';
import '../models/buy_series.dart';
import '../models/saved_portfolio.dart';
import '../services/notification_service.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import 'expert_scrip.dart';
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
  final today = indiaDate(DateTime.now().toUtc());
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
}) {
  if (id != null) return base.replace(id, buys);
  return base.add(
    SavedPortfolio(
      id: 'p_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      buys: buys,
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
