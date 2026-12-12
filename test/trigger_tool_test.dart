import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/state/auth_controller.dart';
import 'package:stock_calendar/state/theme_controller.dart';
import 'package:stock_calendar/theme/calendar_theme.dart';
import 'package:stock_calendar/triggertool/trigger_date_picker.dart';
import 'package:stock_calendar/triggertool/trigger_entry.dart';
import 'package:stock_calendar/triggertool/trigger_file_store.dart';
import 'package:stock_calendar/triggertool/trigger_form_screen.dart';
import 'package:stock_calendar/triggertool/trigger_landing_screen.dart';
import 'package:stock_calendar/triggertool/trigger_list_controller.dart';
import 'package:stock_calendar/triggertool/trigger_list_screen.dart';
import 'package:stock_calendar/triggertool/trigger_search.dart';
import 'package:stock_calendar/triggertool/trigger_transfer.dart';

import 'calendar_flow_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rupee and trigger date text', () {
    expect(formatRupees(675), 'Rs 675');
    expect(formatRupees(675.5), 'Rs 675.5');
    expect(formatTriggerDate(DateTime(2026, 11, 26)), '26/11/2026');
    expect(formatTriggerDate(DateTime(2026, 1, 5)), '05/01/2026');
    expect(
      _entry('1', 'PB FINTECH', 'Policy Bazaar FinTech Ltd').summary,
      'Stop Loss: Rs 675, Target Price: Rs 1670, '
      'Trigger Price: Rs 1470, Trigger Date: 26/11/2026',
    );
  });

  test('search matches a symbol or a name and keeps spaces', () {
    final entries = [
      _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd'),
      _entry('hdfc', 'HDFC BANK', 'HDFC Bank Ltd'),
      _entry('x', 'XFINTECH', 'X Fintech Ltd'),
    ];

    expect(triggersMatching(entries, ''), entries);
    expect(_ids(triggersMatching(entries, 'fin')), ['pb', 'x']);
    expect(_ids(triggersMatching(entries, 'TECH')), ['pb', 'x']);
    expect(_ids(triggersMatching(entries, 'PB')), ['pb']);
    expect(_ids(triggersMatching(entries, 'policy')), ['pb']);
    expect(_ids(triggersMatching(entries, 'pb fin')), ['pb']);
    expect(triggersMatching(entries, 'pbfin'), isEmpty);
    expect(triggersMatching(entries, 'pb  fin'), isEmpty);
    expect(triggersMatching(entries, 'hdfcbank'), isEmpty);
    expect(_ids(triggersMatching(entries, 'hdfc bank')), ['hdfc']);
    expect(triggersMatching(entries, 'stop'), isEmpty);
    expect(triggersMatching(entries, 'trigger'), isEmpty);
    expect(triggersMatching(entries, 'target'), isEmpty);
    expect(triggersMatching(entries, '1470'), isEmpty);
  });

  test('a trigger date is a weekday from today onward', () {
    final today = DateTime(2026, 11, 25);
    expect(canChooseTriggerDate(today, today), isTrue);
    expect(canChooseTriggerDate(DateTime(2026, 11, 24), today), isFalse);
    expect(canChooseTriggerDate(DateTime(2026, 11, 28), today), isFalse);
    expect(canChooseTriggerDate(DateTime(2026, 11, 30), today), isTrue);
    expect(
      validateTriggerForm(
        symbol: '',
        name: 'Policy Bazaar',
        stopLoss: '10',
        targetPrice: '20',
        triggerPrice: '15',
        triggerDate: today,
      ),
      'Enter the stock symbol.',
    );
    expect(
      validateTriggerForm(
        symbol: 'PB',
        name: 'Policy Bazaar',
        stopLoss: '0',
        targetPrice: '20',
        triggerPrice: '15',
        triggerDate: today,
      ),
      'Enter a stop loss greater than zero.',
    );
    expect(
      validateTriggerForm(
        symbol: 'PB',
        name: 'Policy Bazaar',
        stopLoss: '10',
        targetPrice: '20',
        triggerPrice: '15',
        triggerDate: null,
      ),
      'Choose a trigger date.',
    );
    expect(
      validateTriggerForm(
        symbol: ' PB ',
        name: ' Policy Bazaar ',
        stopLoss: '1,670',
        targetPrice: '2000',
        triggerPrice: '1800.5',
        triggerDate: today,
      ),
      isNull,
    );
  });

  test('triggers are kept in a json file', () async {
    final dir = await Directory.systemTemp.createTemp('trigger-file');
    addTearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });
    final store = TriggerFileStore(directory: () async => dir);
    final entry = _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd');
    expect(await store.write([entry]), isNull);
    final again = TriggerFileStore(directory: () async => dir);
    final saved = await again.read();
    expect(saved.single.symbol, 'PB FINTECH');
    expect(saved.single.checkFrequency, marketCheckFrequency);
    expect(saved.single.triggerDate, DateTime(2026, 11, 26));
    expect(
      File('${dir.path}${Platform.pathSeparator}triggers.json').existsSync(),
      isTrue,
    );

    final list = TriggerListController(store: again);
    await list.load();
    await list.remove('pb');
    expect(await again.read(), isEmpty);
  });

  test('a trigger file round trips and a bad file is refused', () {
    expect(writeTriggerFile(const []), isNull);
    expect(describeTriggerExport(1), 'Exported 1 trigger.');
    expect(describeTriggerExport(2), 'Exported 2 triggers.');
    expect(describeTriggerImport(1), 'Imported 1 trigger.');
    expect(describeTriggerImport(3), 'Imported 3 triggers.');
    expect(
      triggerExportFileName(DateTime(2026, 12, 1)),
      'triggers-2026-12-01.json',
    );

    final entry = _entry(
      'pb',
      'PB FINTECH',
      'Policy Bazaar FinTech Ltd',
    ).copyWith(done: true);
    final document = writeTriggerFile([entry])!;
    expect(document.count, 1);
    expect(document.json, startsWith('{\n    "triggers": ['));
    final read = readTriggerFile(document.json);
    expect(read.error, isNull);
    final saved = read.entries.single;
    expect(saved.id, 'pb');
    expect(saved.symbol, 'PB FINTECH');
    expect(saved.name, 'Policy Bazaar FinTech Ltd');
    expect(saved.stopLoss, 675);
    expect(saved.targetPrice, 1670);
    expect(saved.triggerPrice, 1470);
    expect(saved.triggerDate, DateTime(2026, 11, 26));
    expect(saved.checkFrequency, marketCheckFrequency);
    expect(saved.done, isTrue);

    expect(readTriggerFile('{').error, 'This file could not be read.');
    expect(readTriggerFile('[]').error, 'This file is not a list of triggers.');
    expect(
      readTriggerFile('{"triggers": []}').error,
      'This file has no triggers.',
    );
    expect(
      readTriggerFile('{"triggers": [{"symbol": " "}]}').error,
      'Trigger 1 needs a stock symbol.',
    );
    expect(
      readTriggerFile(
        '{"triggers": [{"symbol": "AAA", "name": " ", "stopLoss": 1, "targetPrice": 2, "triggerPrice": 3, "triggerDate": "2026-11-26"}]}',
      ).error,
      'Trigger 1 needs a company name.',
    );
    expect(
      readTriggerFile(
        '{"triggers": [{"symbol": "AAA", "name": "One", "stopLoss": 0, "targetPrice": 2, "triggerPrice": 3, "triggerDate": "2026-11-26"}]}',
      ).error,
      'Trigger 1 needs a stop loss, target price, and trigger price greater than zero.',
    );
    expect(
      readTriggerFile(
        '{"triggers": [{"symbol": "AAA", "name": "One", "stopLoss": 1, "targetPrice": 2, "triggerPrice": 3, "triggerDate": "2026-11-31"}]}',
      ).error,
      'Trigger 1 needs a trigger date as year-month-day.',
    );

    final duplicate = readTriggerFile('''
{"triggers": [
  {"id": "same", "symbol": "AAA", "name": "One", "stopLoss": 1, "targetPrice": 2, "triggerPrice": 3, "triggerDate": "2026-11-26"},
  {"id": "same", "symbol": "BBB", "name": "Two", "stopLoss": 1, "targetPrice": 2, "triggerPrice": 3, "triggerDate": "2026-11-27"}
]}
''');
    expect(duplicate.error, isNull);
    expect(_ids(duplicate.entries), ['same', 'trigger_2']);
    expect(duplicate.entries.last.triggerDate, DateTime(2026, 11, 27));
  });

  test('delete removes one row when the symbol is repeated', () {
    final list = TriggerListController(
      entries: [
        _entry('a', 'PB FINTECH', 'Policy Bazaar FinTech Ltd'),
        _entry('b', 'PB FINTECH', 'Policy Bazaar FinTech Ltd', stopLoss: 700),
      ],
    );
    list.remove('missing');
    expect(list.count, 2);
    list.remove('a');
    expect(list.entries.single.id, 'b');
    expect(list.entries.single.stopLoss, 700);
  });

  testWidgets('auto trigger tool opens its landing page', (tester) async {
    await _openLanding(tester);

    expect(find.byType(TriggerLandingScreen), findsOneWidget);
    expect(find.text('for Investors'), findsOneWidget);
    expect(
      find.text(
        'This tool assists in adding buy trigger at certain conditions that can be met in future.',
      ),
      findsOneWidget,
    );

    final scaffold = find.descendant(
      of: find.byType(TriggerLandingScreen),
      matching: find.byType(Scaffold),
    );
    tester.state<ScaffoldState>(scaffold).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Dark theme'), findsOneWidget);
    final theme = tester
        .element(find.text('Dark theme'))
        .read<ThemeController>();
    expect(theme.mode, ThemeMode.dark);
    expect(find.text('Personal Portfolio'), findsOneWidget);
    expect(find.text('Expert Pick'), findsOneWidget);
    expect(find.text('Add/See Triggers'), findsOneWidget);
    expect(find.text('Import Trigger'), findsOneWidget);
    expect(find.text('Export Trigger'), findsOneWidget);
    expect(find.text('Show Calendar'), findsOneWidget);
    final drawerScroll = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Reset Calendar'),
      80,
      scrollable: drawerScroll,
    );
    expect(find.text('Reset Calendar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Add to Personal Calendar'),
      80,
      scrollable: drawerScroll,
    );
    expect(find.text('Add to Personal Calendar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Dashboard'),
      80,
      scrollable: drawerScroll,
    );
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Stock Calendar AI'), findsWidgets);
    expect(find.text('owner@example.com'), findsOneWidget);

    await tester.tap(find.text('Dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Stock Trigger Insights'), findsOneWidget);
    expect(find.text('No buys through today.'), findsOneWidget);
    expect(find.text('On the way.'), findsNothing);
  });

  testWidgets('add/view triggers button opens the trigger list', (
    tester,
  ) async {
    await _openLanding(tester);

    expect(find.text('Add/View Triggers'), findsOneWidget);
    await tester.tap(find.text('Add/View Triggers'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Stock Trigger List'), findsOneWidget);
    expect(find.text(triggerListIntro), findsOneWidget);
    expect(find.text('Number of Stocks: 0'), findsOneWidget);
    expect(find.text('Insert new trigger'), findsOneWidget);
  });

  testDrive('add/see triggers starts empty', (tester) async {
    await _openLanding(tester);
    final scaffold = find.descendant(
      of: find.byType(TriggerLandingScreen),
      matching: find.byType(Scaffold),
    );
    tester.state<ScaffoldState>(scaffold).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Add/See Triggers'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Stock Trigger List'), findsOneWidget);
    expect(find.text(triggerListIntro), findsOneWidget);
    expect(find.text('Number of Stocks: 0'), findsOneWidget);
    expect(find.text('Search stock...'), findsOneWidget);
    expect(find.text('Insert new trigger'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'fin');
    await tester.pump();
    expect(find.text('Number of Stocks: 0'), findsOneWidget);

    await tester.tap(find.text('Insert new trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(addTriggerTitle), findsOneWidget);
    expect(find.text(addTriggerIntro), findsOneWidget);
    expect(find.text('DD/MM/YYYY'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Add'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Number of Stocks: 0'), findsOneWidget);

    tester
        .state<ScaffoldState>(
          find.descendant(
            of: find.byType(TriggerListScreen),
            matching: find.byType(Scaffold),
          ),
        )
        .openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final imported = writeTriggerFile([
      _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd'),
    ])!.json;
    _mockTriggerDrive(tester, (call) async => imported);
    await tester.tap(find.text('Import Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('On the way.'), findsNothing);
    expect(find.text('Imported 1 trigger.'), findsOneWidget);
    expect(find.text('Number of Stocks: 1'), findsOneWidget);
    expect(find.text('PB FINTECH'), findsOneWidget);
  });

  testWidgets('a trigger row opens details and deletes after yes', (
    tester,
  ) async {
    final list = TriggerListController(
      entries: [
        _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd'),
        _entry('hdfc', 'HDFC BANK', 'HDFC Bank Ltd'),
        _entry('x', 'XFINTECH', 'X Fintech Ltd'),
      ],
    );
    await _pumpList(tester, list);

    expect(find.text('Number of Stocks: 3'), findsOneWidget);
    expect(find.byIcon(Icons.bolt), findsNWidgets(3));
    expect(find.text('PB FINTECH'), findsOneWidget);
    expect(find.text('HDFC BANK'), findsOneWidget);
    expect(find.textContaining('Stop Loss: Rs 675'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'policy');
    await tester.pump();
    expect(find.text('Number of Stocks: 3'), findsOneWidget);
    expect(find.byIcon(Icons.bolt), findsOneWidget);
    expect(find.text('PB FINTECH'), findsOneWidget);
    expect(find.text('HDFC BANK'), findsNothing);
    expect(find.text('Policy Bazaar FinTech Ltd'), findsNothing);

    await tester.tap(find.byIcon(Icons.bolt));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Policy Bazaar FinTech Ltd'), findsOneWidget);
    expect(find.text('Stop Loss: Rs 675'), findsOneWidget);
    expect(find.text('Target Price: Rs 1670'), findsOneWidget);
    expect(find.text('Trigger Price: Rs 1470'), findsOneWidget);
    expect(find.text('Trigger Date: 26/11/2026'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Are you sure?'), findsOneWidget);
    await tester.tap(find.text('No'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Policy Bazaar FinTech Ltd'), findsOneWidget);
    expect(list.count, 3);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Yes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Are you sure?'), findsNothing);
    expect(find.text('Policy Bazaar FinTech Ltd'), findsNothing);
    expect(find.text('PB FINTECH'), findsNothing);
    expect(find.text('Number of Stocks: 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('HDFC BANK'), findsOneWidget);
    expect(find.text('XFINTECH'), findsOneWidget);
    expect(find.text('PB FINTECH'), findsNothing);
  });

  testDrive('import trigger replaces the saved list', (tester) async {
    final raw = writeTriggerFile([
      _entry('hdfc', 'HDFC BANK', 'HDFC Bank Ltd'),
    ])!.json;
    _mockTriggerDrive(tester, (call) async {
      expect(call.method, 'openDrive');
      return raw;
    });
    final list = TriggerListController(
      entries: [_entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd')],
    );
    await _pumpList(tester, list);
    await _openListDrawer(tester);
    await tester.tap(find.text('Import Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Imported 1 trigger.'), findsOneWidget);
    expect(list.entries.single.symbol, 'HDFC BANK');
    expect(find.text('HDFC BANK'), findsOneWidget);
    expect(find.text('PB FINTECH'), findsNothing);
  });

  testDrive('a bad trigger file keeps the list', (tester) async {
    _mockTriggerDrive(tester, (call) async => '{');
    final list = TriggerListController(
      entries: [_entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd')],
    );
    await _pumpList(tester, list);
    await _openListDrawer(tester);
    await tester.tap(find.text('Import Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('This file could not be read.'), findsOneWidget);
    expect(list.entries.single.symbol, 'PB FINTECH');
  });

  testDrive('import trigger asks for a google drive file', (tester) async {
    _mockTriggerDrive(tester, (call) async {
      throw PlatformException(code: 'not_drive');
    });
    final list = TriggerListController(
      entries: [_entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd')],
    );
    await _pumpList(tester, list);
    await _openListDrawer(tester);
    await tester.tap(find.text('Import Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Choose a file in Google Drive.'), findsOneWidget);
    expect(list.entries.single.symbol, 'PB FINTECH');
  });

  testDrive('a cancelled trigger import leaves the list', (tester) async {
    _mockTriggerDrive(tester, (call) async => null);
    final list = TriggerListController(
      entries: [_entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd')],
    );
    await _pumpList(tester, list);
    await _openListDrawer(tester);
    await tester.tap(find.text('Import Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Imported 1 trigger.'), findsNothing);
    expect(list.entries.single.symbol, 'PB FINTECH');
  });

  testDrive('export trigger stores the saved list on google drive', (
    tester,
  ) async {
    String? name;
    String? json;
    _mockTriggerDrive(tester, (call) async {
      final args = Map<String, dynamic>.from(call.arguments as Map);
      name = args['fileName'] as String;
      json = utf8.decode((args['bytes'] as Uint8List));
      return 'content://com.google.android.apps.docs.storage/document/triggers.json';
    });
    final entry = _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd');
    final list = TriggerListController(store: _MemoryStore([entry]));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: list,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => exportTriggers(context),
                child: const Text('Export'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Export'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Exported 1 trigger.'), findsOneWidget);
    expect(name, triggerExportFileName(DateTime.now()));
    expect(readTriggerFile(json!).entries.single.symbol, 'PB FINTECH');
    expect(list.entries.single.symbol, 'PB FINTECH');
  });

  testDrive('export trigger from the menu writes the open list', (
    tester,
  ) async {
    _mockTriggerDrive(tester, (call) async {
      expect(call.method, 'saveJson');
      return 'content://com.google.android.apps.docs.storage/document/triggers.json';
    });
    final list = TriggerListController(
      entries: [
        _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd'),
        _entry('hdfc', 'HDFC BANK', 'HDFC Bank Ltd'),
      ],
    );
    await _pumpList(tester, list);
    await _openListDrawer(tester);
    final drawerScroll = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Export Trigger'),
      80,
      scrollable: drawerScroll,
    );
    await tester.tap(find.text('Export Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Exported 2 triggers.'), findsOneWidget);
  });

  testDrive('an empty trigger list is not exported', (tester) async {
    var called = false;
    _mockTriggerDrive(tester, (call) async {
      called = true;
      return null;
    });
    await _pumpList(tester, TriggerListController());
    await _openListDrawer(tester);
    final drawerScroll = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Export Trigger'),
      80,
      scrollable: drawerScroll,
    );
    await tester.tap(find.text('Export Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(noTriggersToExport), findsOneWidget);
    expect(called, isFalse);
  });

  testDrive('a cancelled trigger export stays quiet', (tester) async {
    _mockTriggerDrive(tester, (call) async => null);
    await _pumpList(
      tester,
      TriggerListController(
        entries: [_entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd')],
      ),
    );
    await _openListDrawer(tester);
    await tester.tap(find.text('Export Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Exported 1 trigger.'), findsNothing);
    expect(find.text('This file could not be saved.'), findsNothing);
  });

  testWidgets('add stores a trigger and returns to the list', (tester) async {
    final store = _MemoryStore();
    final list = TriggerListController(store: store);
    await _pumpList(tester, list, now: () => DateTime(2026, 11, 25));
    await tester.tap(find.text('Insert new trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pump();
    expect(find.text('Enter the stock symbol.'), findsOneWidget);
    expect(find.text(addTriggerTitle), findsOneWidget);

    final fields = find.descendant(
      of: find.byType(TriggerFormScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'PB FINTECH');
    await tester.enterText(fields.at(1), 'Policy Bazaar FinTech Ltd');
    await tester.enterText(fields.at(2), '0');
    await tester.enterText(fields.at(3), '1670');
    await tester.enterText(fields.at(4), '1470');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pump();
    expect(find.text('Enter a stop loss greater than zero.'), findsOneWidget);
    await tester.enterText(fields.at(2), '675');

    await tester.ensureVisible(find.text('DD/MM/YYYY'));
    await tester.tap(find.text('DD/MM/YYYY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.text('20'));
    await tester.pump();
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.text('28').last);
    await tester.pump();
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.text('4').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('04/12/2026'), findsOneWidget);

    await tester.tap(find.text('04/12/2026'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('December 2026'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('04/12/2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Frequency details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(frequencyNote), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(frequencyNote), findsNothing);
    expect(find.text(marketCheckFrequency), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    expect(find.text('Stock Trigger List'), findsOneWidget);
    expect(find.text('Number of Stocks: 1'), findsOneWidget);
    expect(find.text('PB FINTECH'), findsOneWidget);
    expect(find.textContaining('Trigger Date: 04/12/2026'), findsOneWidget);
    expect(store.entries.single.checkFrequency, marketCheckFrequency);
    expect(store.entries.single.name, 'Policy Bazaar FinTech Ltd');
  });

  testWidgets('edit opens the saved trigger and save updates that row', (
    tester,
  ) async {
    final store = _MemoryStore([
      _entry('pb', 'PB FINTECH', 'Policy Bazaar FinTech Ltd'),
    ]);
    final list = TriggerListController(store: store);
    await list.load();
    await _pumpList(tester, list);
    await tester.pump();

    await tester.tap(find.text('PB FINTECH'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Edit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(editTriggerTitle), findsOneWidget);
    expect(find.text(editTriggerIntro), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Save'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
    expect(_field(tester, 0), 'PB FINTECH');
    expect(_field(tester, 1), 'Policy Bazaar FinTech Ltd');
    expect(_field(tester, 2), '675');
    expect(_field(tester, 4), '1470');
    expect(find.text('26/11/2026'), findsOneWidget);

    await tester.enterText(
      find
          .descendant(
            of: find.byType(TriggerFormScreen),
            matching: find.byType(TextField),
          )
          .at(0),
      'PB FINTECH PLUS',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.byType(TriggerFormScreen), findsNothing);
    expect(find.text('Stock Trigger List'), findsOneWidget);
    expect(find.text('Number of Stocks: 1'), findsOneWidget);
    expect(find.text('PB FINTECH PLUS'), findsOneWidget);
    expect(find.text('PB FINTECH'), findsNothing);
    expect(store.entries.single.id, 'pb');
    expect(store.entries.single.symbol, 'PB FINTECH PLUS');
  });

  testWidgets('editing a finished trigger starts checking again', (
    tester,
  ) async {
    final store = _MemoryStore([
      _entry(
        'pb',
        'PB FINTECH',
        'Policy Bazaar FinTech Ltd',
      ).copyWith(done: true),
    ]);
    final list = TriggerListController(store: store);
    await list.load();
    await _pumpList(tester, list);
    await tester.pump();

    expect(find.text('Done'), findsOneWidget);
    await tester.tap(find.text('PB FINTECH'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Added to calendar'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.entries.single.done, isFalse);
    expect(find.text('Done'), findsNothing);
  });
}

TriggerEntry _entry(
  String id,
  String symbol,
  String name, {
  num stopLoss = 675,
}) {
  return TriggerEntry(
    id: id,
    symbol: symbol,
    name: name,
    stopLoss: stopLoss,
    targetPrice: 1670,
    triggerPrice: 1470,
    triggerDate: DateTime(2026, 11, 26),
  );
}

List<String> _ids(List<TriggerEntry> entries) {
  return entries.map((entry) => entry.id).toList();
}

Future<void> _openLanding(WidgetTester tester) async {
  await pumpApp(tester);
  await register(tester);
  await tester.tap(find.text("Let's Get Started"));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  final card = find.text('Auto Trigger Tool');
  await tester.ensureVisible(card);
  await tester.tap(card);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

String _field(WidgetTester tester, int index) {
  final fields = find.descendant(
    of: find.byType(TriggerFormScreen),
    matching: find.byType(TextField),
  );
  return tester.widget<TextField>(fields.at(index)).controller!.text;
}

Future<void> _pumpList(
  WidgetTester tester,
  TriggerListController list, {
  DateTime Function()? now,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final theme = ThemeController(prefs)..load();
  final auth = AuthController(prefs, firebaseActive: false);
  await auth.restore();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider<TriggerListController>.value(value: list),
      ],
      child: MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: theme.mode,
        home: TriggerListScreen(controller: list, now: now),
      ),
    ),
  );
  await tester.pump();
}

void testDrive(String description, WidgetTesterCallback body) {
  testWidgets(
    description,
    body,
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

void _mockTriggerDrive(
  WidgetTester tester,
  Future<Object?> Function(MethodCall call) handle,
) {
  const channel = MethodChannel('stockcalendar/trigger');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    handle,
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });
}

Future<void> _openListDrawer(WidgetTester tester) async {
  tester
      .state<ScaffoldState>(
        find.descendant(
          of: find.byType(TriggerListScreen),
          matching: find.byType(Scaffold),
        ),
      )
      .openDrawer();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

class _MemoryStore implements TriggerStore {
  _MemoryStore([List<TriggerEntry> entries = const []])
    : entries = List<TriggerEntry>.of(entries);

  List<TriggerEntry> entries;

  @override
  Future<List<TriggerEntry>> read() async => List<TriggerEntry>.of(entries);

  @override
  Future<String?> write(List<TriggerEntry> next) async {
    entries = List<TriggerEntry>.of(next);
    return null;
  }
}
