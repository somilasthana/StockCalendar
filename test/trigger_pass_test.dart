import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/logic/dates.dart';
import 'package:stock_calendar/models/buy_series.dart';
import 'package:stock_calendar/services/notification_service.dart';
import 'package:stock_calendar/state/calendar_controller.dart';
import 'package:stock_calendar/triggertool/trigger_entry.dart';
import 'package:stock_calendar/triggertool/trigger_pass.dart';
import 'package:stock_calendar/triggertool/trigger_schedule.dart';
import 'package:stock_calendar/widgets/buy_sheet.dart';

void main() {
  test('only the latest started weekday slot is due', () {
    final fridayEarly = DateTime.utc(2026, 11, 27, 3, 59);
    expect(
      dueTriggerSlot(nowUtc: fridayEarly, lastCompletedKey: null),
      isNull,
    );

    final open = dueTriggerSlot(
      nowUtc: DateTime.utc(2026, 11, 27, 4),
      lastCompletedKey: null,
    );
    expect(open?.key, '2026-11-27T09:30');

    final midday = dueTriggerSlot(
      nowUtc: DateTime.utc(2026, 11, 27, 7),
      lastCompletedKey: null,
    );
    expect(midday?.key, '2026-11-27T11:30');

    expect(
      dueTriggerSlot(
        nowUtc: DateTime.utc(2026, 11, 27, 7),
        lastCompletedKey: '2026-11-27T11:30',
      ),
      isNull,
    );

    expect(
      dueTriggerSlot(
        nowUtc: DateTime.utc(2026, 11, 28, 4),
        lastCompletedKey: null,
      ),
      isNull,
    );

    final monday = dueTriggerSlot(
      nowUtc: DateTime.utc(2026, 11, 30, 4),
      lastCompletedKey: '2026-11-27T15:15',
    );
    expect(monday?.key, '2026-11-30T09:30');
  });

  test('the next clock skips the weekend', () {
    expect(
      nextTriggerInstant(DateTime.utc(2026, 11, 27, 4)),
      DateTime.utc(2026, 11, 27, 6),
    );
    expect(
      nextTriggerInstant(DateTime.utc(2026, 11, 27, 10)),
      DateTime.utc(2026, 11, 30, 4),
    );
  });

  test('a price above the trigger adds one buy and marks the note', () async {
    final pass = await runTriggerPass(
      entries: [_trigger('itc', price: 400, date: DateTime(2026, 11, 27))],
      indiaToday: DateTime(2026, 11, 27),
      fetchPrice: (_) async => 401,
      pauseBetweenTries: () async {},
      createdAt: DateTime.utc(2026, 11, 27, 4),
    );

    expect(pass.failures, isEmpty);
    expect(pass.hits, hasLength(1));
    final hit = pass.hits.single;
    expect(hit.notice.title, 'Buy Signal for ITC');
    expect(
      hit.notice.body,
      'Stock buy signal beating trigger price Rs 400',
    );
    expect(hit.buy.id, 'trigger-itc');
    expect(hit.buy.symbol, 'ITC');
    expect(hit.buy.stockName, 'ITC Ltd');
    expect(hit.buy.fromTrigger, isTrue);
    expect(hit.buy.triggerPrice, 400);
    expect(hit.buy.frequency, RepeatFrequency.none);
    expect(hit.buy.anchorDate, DateTime(2026, 11, 27));
    expect(hit.buy.numberOfShares, 1);
  });

  test('an equal or lower price does not add a buy', () async {
    final equal = await runTriggerPass(
      entries: [_trigger('itc', price: 400, date: DateTime(2026, 11, 20))],
      indiaToday: DateTime(2026, 11, 27),
      fetchPrice: (_) async => 400,
      pauseBetweenTries: () async {},
    );
    final lower = await runTriggerPass(
      entries: [_trigger('itc', price: 400, date: DateTime(2026, 11, 20))],
      indiaToday: DateTime(2026, 11, 27),
      fetchPrice: (_) async => 399,
      pauseBetweenTries: () async {},
    );
    expect(equal.hits, isEmpty);
    expect(lower.hits, isEmpty);
  });

  test('a future trigger date and a finished trigger are skipped', () async {
    var calls = 0;
    final pass = await runTriggerPass(
      entries: [
        _trigger('later', price: 10, date: DateTime(2026, 11, 30)),
        _trigger('done', price: 10, date: DateTime(2026, 11, 20)).copyWith(
          done: true,
        ),
      ],
      indiaToday: DateTime(2026, 11, 27),
      fetchPrice: (_) async {
        calls++;
        return 100;
      },
      pauseBetweenTries: () async {},
    );
    expect(calls, 0);
    expect(pass.hits, isEmpty);
    expect(pass.failures, isEmpty);
  });

  test('three failed pulls notify once, then a later buy still notifies', () async {
    final pauses = <int>[];
    final calls = <String>[];
    final pass = await runTriggerPass(
      entries: [
        _trigger('bad', price: 10, date: DateTime(2026, 11, 20)),
        _trigger('quiet', price: 10, date: DateTime(2026, 11, 20)),
        _trigger('good', price: 10, date: DateTime(2026, 11, 20)),
      ],
      indiaToday: DateTime(2026, 11, 27),
      fetchPrice: (symbol) async {
        calls.add(symbol);
        if (symbol == 'GOOD') return 11;
        throw Exception('offline');
      },
      pauseBetweenTries: () async => pauses.add(1),
    );

    expect(calls.where((symbol) => symbol == 'BAD'), hasLength(3));
    expect(calls.where((symbol) => symbol == 'QUIET'), hasLength(3));
    expect(calls.where((symbol) => symbol == 'GOOD'), hasLength(1));
    expect(pauses, hasLength(4));
    expect(pass.failures.single.title, 'Unable to pull price for BAD');
    expect(pass.hits.single.notice.title, 'Buy Signal for GOOD');
  });

  test('a pull that fails twice then succeeds is a buy', () async {
    var tries = 0;
    final pass = await runTriggerPass(
      entries: [_trigger('itc', price: 10, date: DateTime(2026, 11, 20))],
      indiaToday: DateTime(2026, 11, 27),
      fetchPrice: (_) async {
        tries++;
        if (tries < 3) return null;
        return 12;
      },
      pauseBetweenTries: () async {},
    );
    expect(tries, 3);
    expect(pass.failures, isEmpty);
    expect(pass.hits, hasLength(1));
  });

  test('retry delay is a few seconds', () {
    expect(randomRetryDelay((_) => 0), const Duration(seconds: 2));
    expect(randomRetryDelay((_) => 6), const Duration(seconds: 8));
  });

  testWidgets('a trigger buy cannot be edited and can be removed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final calendar = CalendarController(prefs, NotificationService());
    final signal = _buy(fromTrigger: true);
    final manual = _buy(fromTrigger: false, id: 'hand');

    await tester.pumpWidget(_sheetApp(calendar));
    await tester.tap(find.text('Open signal'));
    await tester.pumpAndSettle();

    expect(find.text('Remove'), findsOneWidget);
    expect(find.text('Buy'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    expect(
      tester.widgetList<TextField>(find.byType(TextField)).every(
        (field) => field.readOnly,
      ),
      isTrue,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open manual'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNotNull,
    );
    expect(signal.fromTrigger, isTrue);
    expect(manual.fromTrigger, isFalse);
  });
}

TriggerEntry _trigger(String id, {required num price, required DateTime date}) {
  return TriggerEntry(
    id: id,
    symbol: id.toUpperCase(),
    name: '${id.toUpperCase()} Ltd',
    stopLoss: 1,
    targetPrice: price + 20,
    triggerPrice: price,
    triggerDate: date,
  );
}

BuySeries _buy({required bool fromTrigger, String id = 'trigger-1'}) {
  return BuySeries(
    id: id,
    stockName: 'ITC Ltd',
    symbol: 'ITC',
    notes: 'Stock buy signal beating trigger price Rs 400',
    anchorDate: DateTime(2026, 11, 27),
    frequency: RepeatFrequency.none,
    interval: 1,
    endType: RepeatEnd.forever,
    fromTrigger: fromTrigger,
    createdAt: DateTime.utc(2026, 11, 27),
  );
}

Widget _sheetApp(CalendarController calendar) {
  return ChangeNotifierProvider<CalendarController>.value(
    value: calendar,
    child: MaterialApp(
      home: Builder(
        builder: (context) {
          return Column(
            children: [
              TextButton(
                onPressed: () => showBuySheet(
                  context,
                  day: DateTime(2026, 11, 27),
                  existing: _buy(fromTrigger: true),
                ),
                child: const Text('Open signal'),
              ),
              TextButton(
                onPressed: () => showBuySheet(
                  context,
                  day: DateTime(2026, 11, 27),
                  existing: _buy(fromTrigger: false, id: 'hand'),
                ),
                child: const Text('Open manual'),
              ),
            ],
          );
        },
      ),
    ),
  );
}
