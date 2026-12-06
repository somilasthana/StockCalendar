import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_calendar/expertpick/expert_opinion_screen.dart';
import 'package:stock_calendar/expertpick/expert_scrip.dart';
import 'package:stock_calendar/expertpick/personal_range_dialog.dart';
import 'package:stock_calendar/logic/dates.dart';
import 'package:stock_calendar/models/buy_series.dart';
import 'package:stock_calendar/models/expert_run.dart';
import 'package:stock_calendar/widgets/day_view.dart';
import 'package:stock_calendar/widgets/month_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('lump sum drops a dearer stock and buys the rest', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    List<BuySeries>? saved;
    String? summary;
    const scrip = ExpertScrip(
      title: 'Roadmap',
      authorName: 'Ada',
      investmentFirm: 'Firm',
      description: 'A note',
      publishedDate: '2020-01-02',
      youtubeUrl: '',
      stocks: [
        ExpertStock(name: 'Alpha Ltd', code: 'AAA'),
        ExpertStock(name: 'Beta Ltd', code: 'BBB'),
        ExpertStock(name: 'Costly Ltd', code: 'CCC'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ExpertOpinionScreen(
          scrips: const [scrip],
          clock: () => DateTime.utc(2026, 11, 23, 4),
          prices: (_, _, _) async => const {
            'AAA': {'2026-11-20': 6000},
            'BBB': {'2026-11-23': 4000},
            'CCC': {'2026-11-20': 11000},
          },
          onApply: (buys) async {
            saved = buys;
            return null;
          },
          onCommitted: (commit) => summary = commit.summary,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _choose(tester, lumpSumAmountPerStock);
    await _choose(tester, 'Rs 10000');
    await tester.tap(find.widgetWithText(FilledButton, expertPerformanceLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20'));
    await _until(tester, find.textContaining('dropped from the analysis'));

    expect(find.textContaining('Costly Ltd'), findsOneWidget);
    expect(find.textContaining('purchase price is higher'), findsOneWidget);
    await tester.tap(find.text('OK'));
    for (var i = 0; i < 20 && summary == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(summary, 'Added 2 buys.');
    expect(saved, isNotNull);
    expect(
      saved!.map(
        (buy) =>
            '${formatIsoDate(buy.anchorDate)} ${buy.symbol} ${buy.numberOfShares} ${buy.lumpSum}',
      ),
      ['2026-11-20 AAA 1 true', '2026-11-23 BBB 2 true'],
    );
    expect(saved!.every((buy) => buy.frequency == RepeatFrequency.none), isTrue);
  });

  testWidgets('the personal lump sum dialog asks for one investment date', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showInvestmentDateDialog(
              context,
              today: DateTime(2026, 11, 23),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Investment Date'), findsOneWidget);
    expect(find.text('Start Date'), findsNothing);
    expect(find.text('End Date'), findsNothing);
    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets('an investment date after today is kept', (tester) async {
    DateTime? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked = await showInvestmentDateDialog(
                context,
                today: DateTime(2026, 12, 6),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('7').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(picked, DateTime(2026, 12, 6).add(const Duration(days: 1)));
    expect(find.text('The investment date is after today.'), findsNothing);
  });

  testWidgets('the personal calendar marks a lump sum with a rupee', (
    tester,
  ) async {
    final buy = BuySeries(
      id: '1',
      stockName: 'Alpha Ltd',
      symbol: 'AAA',
      notes: 'Based on Expert Scrip Roadmap we bought 1 from the market at the closing price',
      anchorDate: DateTime(2026, 11, 20),
      frequency: RepeatFrequency.none,
      interval: 1,
      endType: RepeatEnd.forever,
      createdAt: DateTime.utc(2026, 11, 23),
      lumpSum: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 700,
            child: MonthView(
              visible: DateTime(2026, 11, 20),
              selected: DateTime(2026, 11, 20),
              series: [buy],
              onDay: (_) {},
              onMonth: (_) {},
              markLumpSum: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.currency_rupee), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DayView(
            selected: DateTime(2026, 11, 20),
            series: [buy],
            onOpenBuy: (_) {},
            markLumpSum: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.currency_rupee), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsOneWidget);
}

Future<void> _choose(WidgetTester tester, String label) async {
  final dropdowns = find.byType(DropdownButtonFormField<String>);
  final index = label == lumpSumAmountPerStock ? 1 : 2;
  await tester.ensureVisible(dropdowns.at(index));
  await tester.tap(dropdowns.at(index));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}
