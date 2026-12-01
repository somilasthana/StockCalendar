import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/models/buy_series.dart';
import 'package:stock_calendar/services/notification_service.dart';
import 'package:stock_calendar/state/auth_controller.dart';
import 'package:stock_calendar/state/theme_controller.dart';
import 'package:stock_calendar/triggertool/trigger_calendar_screen.dart';
import 'package:stock_calendar/triggertool/trigger_series_repository.dart';

void main() {
  test('buy signals stay in the trigger file until reset', () async {
    final dir = await Directory.systemTemp.createTemp('trigger-buys');
    addTearDown(() => dir.delete(recursive: true));
    final repo = TriggerSeriesRepository(directory: () async => dir);
    await repo.saveNew(_signal());

    final reloaded = TriggerSeriesRepository(directory: () async => dir);
    final saved = await reloaded.watch().first;
    expect(saved, hasLength(1));
    expect(saved.single.symbol, 'ITC');
    expect(saved.single.fromTrigger, isTrue);
    expect(
      saved.single.notes,
      'Stock buy signal beating trigger price Rs 400',
    );
    expect(saved.single.anchorDate, DateTime(2026, 11, 20));

    await repo.saveNew(_signal());
    expect(await reloaded.watch().first, hasLength(1));

    await repo.clearAll();
    final file = File(
      '${dir.path}${Platform.pathSeparator}trigger_buys.json',
    );
    expect(file.existsSync(), isFalse);
  });

  testWidgets('show calendar stays closed when there is no buy signal', (
    tester,
  ) async {
    final calendar = await _calendar();
    final auth = await _auth();
    final theme = ThemeController(await SharedPreferences.getInstance())
      ..load();
    await tester.pumpWidget(_harness(calendar, auth: auth, theme: theme));
    await tester.tap(find.text('Show Calendar'));
    await tester.pumpAndSettle();

    expect(find.text(nothingToShowOnTriggerCalendar), findsOneWidget);
    expect(find.byType(TriggerCalendarScreen), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text(nothingToShowOnTriggerCalendar), findsNothing);
  });

  testWidgets('show calendar lists the signal and reset removes it', (
    tester,
  ) async {
    final calendar = await _calendar(initial: [_signal()]);
    calendar.select(DateTime(2026, 11, 20));
    final auth = await _auth();
    final theme = ThemeController(await SharedPreferences.getInstance())
      ..load();
    await tester.pumpWidget(_harness(calendar, auth: auth, theme: theme));
    await tester.tap(find.text('Show Calendar'));
    await tester.pumpAndSettle();

    expect(find.byType(TriggerCalendarScreen), findsOneWidget);
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    expect(find.text('ITC Ltd'), findsWidgets);
    expect(
      find.textContaining('Stock buy signal beating trigger price Rs 400'),
      findsOneWidget,
    );

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    tester
        .state<ScaffoldState>(
          find.descendant(
            of: find.byType(TriggerCalendarScreen),
            matching: find.byType(Scaffold),
          ),
        )
        .openDrawer();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Reset Calendar'),
      80,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'Reset Calendar'))
        .onTap!
        .call();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();

    expect(find.text('Every buy signal was removed.'), findsOneWidget);
    expect(calendar.series, isEmpty);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  });
}

Future<TriggerCalendarController> _calendar({List<BuySeries>? initial}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final calendar = TriggerCalendarController(prefs, NotificationService());
  await openTriggerCalendar(calendar: calendar, initial: initial ?? const []);
  return calendar;
}

BuySeries _signal() {
  return BuySeries(
    id: 'trigger-itc',
    stockName: 'ITC Ltd',
    symbol: 'ITC',
    notes: 'Stock buy signal beating trigger price Rs 400',
    anchorDate: DateTime(2026, 11, 20),
    frequency: RepeatFrequency.none,
    interval: 1,
    endType: RepeatEnd.forever,
    fromTrigger: true,
    createdAt: DateTime.utc(2026, 11, 20),
  );
}

Future<AuthController> _auth() async {
  final auth = AuthController(
    await SharedPreferences.getInstance(),
    firebaseActive: false,
  );
  await auth.restore();
  return auth;
}

Widget _harness(
  TriggerCalendarController calendar, {
  required AuthController auth,
  required ThemeController theme,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<TriggerCalendarController>.value(value: calendar),
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: theme),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) {
          return TextButton(
            onPressed: () => presentTriggerCalendar(context),
            child: const Text('Show Calendar'),
          );
        },
      ),
    ),
  );
}
