import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stock_calendar/app.dart';
import 'package:stock_calendar/logic/dates.dart';
import 'package:stock_calendar/screens/personal_landing_screen.dart';
import 'package:stock_calendar/services/notification_service.dart';
import 'package:stock_calendar/state/auth_controller.dart';
import 'package:stock_calendar/state/calendar_controller.dart';
import 'package:stock_calendar/state/theme_controller.dart';

Future<void> pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  rootBundle.evict('assets/data.json');
  final prefs = await SharedPreferences.getInstance();
  final theme = ThemeController(prefs)..load();
  final auth = AuthController(prefs, firebaseActive: false);
  await auth.restore();
  final calendar = CalendarController(prefs, NotificationService());
  await tester.pumpWidget(
    MyStockApp(theme: theme, auth: auth, calendar: calendar),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> pressSave(WidgetTester tester) async {
  final button = tester.widget<FilledButton>(
    find.widgetWithText(FilledButton, 'Save'),
  );
  button.onPressed!.call();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> chooseView(WidgetTester tester, String label) async {
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .popUntil((route) => route.settings.name == '/calendar' || route.isFirst);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  tester.widget<ListTile>(find.widgetWithText(ListTile, label)).onTap!.call();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> enterCalendar(WidgetTester tester) async {
  final start = find.text("Let's Get Started");
  await tester.ensureVisible(start);
  await tester.tap(start);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  final card = find.text('Personal Stock Calendar');
  await tester.ensureVisible(card);
  await tester.tap(card);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  tester.widget<ListTile>(find.widgetWithText(ListTile, 'Month')).onTap!.call();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> register(WidgetTester tester) async {
  final raw = await rootBundle.loadString('assets/data.json');
  final secret =
      (jsonDecode(raw) as Map<String, dynamic>)['secretKey'] as String;
  await tester.enterText(find.byType(TextField).at(0), 'owner@example.com');
  await tester.enterText(find.byType(TextField).at(1), '1234');
  await tester.enterText(find.byType(TextField).at(2), secret);
  await tester.tap(find.text('Registration'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> tapDay(WidgetTester tester, int day) async {
  final finder = find.text('$day').hitTestable();
  final texts = tester.widgetList<Text>(finder).toList();
  expect(texts, isNotEmpty);
  final marked = texts.where(
    (text) => text.style?.fontWeight == FontWeight.w600,
  );
  final chosen = marked.length == 1
      ? marked.single
      : (texts.toList()..sort((a, b) {
              final left = a.style?.color?.computeLuminance() ?? 1;
              final right = b.style?.color?.computeLuminance() ?? 1;
              return left.compareTo(right);
            }))
            .first;
  await tester.tap(find.byWidget(chosen));
}

DateTime weekdayNear(DateTime today) {
  final day = dateOnly(today);
  if (!isWeekend(day)) return day;
  final earlier = addDays(day, day.weekday == DateTime.sunday ? -2 : -1);
  if (earlier.month == day.month) return earlier;
  return addDays(day, day.weekday == DateTime.saturday ? 2 : 1);
}

void main() {
  testWidgets('sign in, add a buy, and open the other views', (tester) async {
    await pumpApp(tester);

    expect(find.text('Stock Calendar AI'), findsOneWidget);
    expect(find.text('Secret Key'), findsOneWidget);
    await register(tester);
    await enterCalendar(tester);

    final today = dateOnly(DateTime.now());
    expect(find.text(monthTitle(today)), findsOneWidget);
    expect(find.text('Portfolio Choice'), findsOneWidget);
    expect(find.text('My Portfolio'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Delete'))
          .onPressed,
      isNull,
    );
    expect(
      find.text('Buys stay on this device until Firebase is connected.'),
      findsNothing,
    );

    final closed = isWeekend(today) ? today : null;
    if (closed != null) {
      await tapDay(tester, closed.day);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Stock to buy'), findsNothing);
    }

    final openDay = weekdayNear(today);
    await tapDay(tester, openDay.day);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Stock to buy'), findsWidgets);

    await tester.enterText(find.byType(TextField).at(0), 'ITC Limited');
    await tester.enterText(find.byType(TextField).at(1), 'itc');
    await pressSave(tester);

    expect(find.text('ITC Limited'), findsWidgets);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Delete'))
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('ITC Limited').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ITC'), findsWidgets);

    tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'ITC Limited'))
        .onTap!
        .call();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).at(0), 'ITC Hotels');
    await pressSave(tester);
    expect(find.text('ITC Hotels'), findsWidgets);

    final shown = Provider.of<CalendarController>(
      tester.element(find.text('Portfolio Choice')),
      listen: false,
    ).selected;
    await chooseView(tester, 'Week');
    expect(find.text(weekTitle(shown)), findsOneWidget);

    await chooseView(tester, 'Day');
    expect(find.text('ITC Hotels'), findsOneWidget);

    await chooseView(tester, 'Year');
    expect(find.text('${shown.year}'), findsOneWidget);
    final monthName = monthLong[shown.month - 1];
    await tester.scrollUntilVisible(
      find.text(monthName),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(monthName), findsOneWidget);
  });

  testWidgets('empty symbol is rejected', (tester) async {
    await pumpApp(tester);
    await register(tester);
    await enterCalendar(tester);

    final openDay = weekdayNear(dateOnly(DateTime.now()));
    await tapDay(tester, openDay.day);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).at(0), 'Reliance');
    await pressSave(tester);
    expect(find.text('Enter the stock symbol.'), findsOneWidget);
  });

  testWidgets('personal stock calendar opens its landing page', (tester) async {
    await pumpApp(tester);
    await register(tester);
    final start = find.text("Let's Get Started");
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Personal Stock Calendar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Personal Stock Calendar'), findsWidgets);
    expect(find.text('for InvestorsZ'), findsOneWidget);
    expect(
      find.text('Keep track of all our investments at one place.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Learn the unit purchase performance of your portfolio by clicking on dashboard.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'This tool facilitates transparency and sharing of stock portfolio details with peers and friends.',
      ),
      findsOneWidget,
    );
    final landing = find.byType(PersonalLandingScreen);
    expect(
      find.descendant(
        of: landing,
        matching: find.byIcon(Icons.savings_outlined),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: landing, matching: find.byIcon(Icons.bar_chart)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: landing,
        matching: find.byIcon(Icons.groups_outlined),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: landing, matching: find.byIcon(Icons.bolt)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: landing,
        matching: find.byIcon(Icons.notifications_active),
      ),
      findsNothing,
    );
    expect(find.text('My Personal Calendar'), findsOneWidget);
    expect(find.text('Import Portfolio'), findsOneWidget);

    await tester.tap(find.text('My Personal Calendar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(monthTitle(dateOnly(DateTime.now()))), findsOneWidget);
    expect(find.text('Portfolio Choice'), findsOneWidget);
    expect(find.text('My Portfolio'), findsOneWidget);
  });

  testWidgets('home control returns to the tool cards', (tester) async {
    await pumpApp(tester);
    await register(tester);
    await enterCalendar(tester);
    expect(find.text('for InvestorsZ').hitTestable(), findsNothing);

    await tester.tap(find.byTooltip('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('for InvestorsZ').hitTestable(), findsOneWidget);

    tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'Home'))
        .onTap!
        .call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Happy Investing,'), findsOneWidget);
    expect(find.text('Personal Stock Calendar').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Menu').hitTestable(), findsNothing);
  });

  testWidgets('wrong secret key stays on registration', (tester) async {
    await pumpApp(tester);
    await tester.enterText(find.byType(TextField).at(0), 'owner@example.com');
    await tester.enterText(find.byType(TextField).at(1), '1234');
    await tester.enterText(find.byType(TextField).at(2), 'wrong-key');
    await tester.tap(find.text('Registration'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Insert the correct secret key.'), findsOneWidget);
    expect(find.text('Registration'), findsOneWidget);
  });

  testWidgets('sign in after log out hides the secret key', (tester) async {
    await pumpApp(tester);
    await register(tester);
    final auth = Provider.of<AuthController>(
      tester.element(find.byType(Scaffold)),
      listen: false,
    );
    await auth.signOut();
    await tester.pump();
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Secret Key'), findsNothing);
    expect(find.text('Create an account'), findsNothing);
    expect(find.text('Forgot password'), findsNothing);
  });
}
