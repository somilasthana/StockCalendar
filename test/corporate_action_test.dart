import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_calendar/corporateaction/corporate_landing_screen.dart';
import 'package:stock_calendar/expertpick/expert_landing_screen.dart';
import 'package:stock_calendar/screens/personal_landing_screen.dart';
import 'package:stock_calendar/triggertool/trigger_landing_screen.dart';

import 'calendar_flow_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('corporate action card opens its landing page', (tester) async {
    await _openCorporateLanding(tester);

    expect(find.byType(CorporateLandingScreen), findsOneWidget);
    expect(find.text('Corporate Events'), findsOneWidget);
    expect(find.text("at Investors' fingertips"), findsOneWidget);
    expect(
      find.text(
        'Being an owner of a company by purchasing stocks, information on corporate actions and events is key to making future investment decisions. Unfortunately, this information is buried deep on NSE and BSE exchange websites, making it hard to keep track of them.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.business_center), findsWidgets);

    final scaffold = find.descendant(
      of: find.byType(CorporateLandingScreen),
      matching: find.byType(Scaffold),
    );
    tester.state<ScaffoldState>(scaffold).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.widgetWithText(ListTile, 'Home'), findsOneWidget);
    expect(find.text('Dark theme'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Personal Portfolio'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Expert Pick'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Auto Trigger'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Corporate Action'), findsNothing);
    expect(find.text('Stock Calendar AI'), findsWidgets);
    expect(find.text('owner@example.com'), findsOneWidget);

    final personal = tester.getCenter(
      find.widgetWithText(ListTile, 'Personal Portfolio'),
    );
    final expert = tester.getCenter(
      find.widgetWithText(ListTile, 'Expert Pick'),
    );
    final trigger = tester.getCenter(
      find.widgetWithText(ListTile, 'Auto Trigger'),
    );
    final dark = tester.getCenter(find.text('Dark theme'));
    expect(dark.dy, lessThan(personal.dy));
    expect(personal.dy, lessThan(expert.dy));
    expect(expert.dy, lessThan(trigger.dy));
  });

  testWidgets('corporate action menu opens the other landing pages', (
    tester,
  ) async {
    await _openCorporateLanding(tester);
    final landing = find.byType(CorporateLandingScreen);

    Future<void> openMenu() async {
      tester
          .state<ScaffoldState>(
            find.descendant(of: landing, matching: find.byType(Scaffold)),
          )
          .openDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await openMenu();
    tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'Personal Portfolio'))
        .onTap!
        .call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(PersonalLandingScreen), findsOneWidget);
    expect(find.text('for InvestorsZ').hitTestable(), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await openMenu();
    tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'Expert Pick'))
        .onTap!
        .call();
    await tester.pump();
    for (
      var i = 0;
      i < 40 &&
          find.text('Portfolio Exploration').hitTestable().evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(ExpertLandingScreen), findsOneWidget);
    expect(find.text('Portfolio Exploration').hitTestable(), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await openMenu();
    tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'Auto Trigger'))
        .onTap!
        .call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TriggerLandingScreen), findsOneWidget);
    expect(find.text('for Investors').hitTestable(), findsOneWidget);
  });
}

Future<void> _openCorporateLanding(WidgetTester tester) async {
  await pumpApp(tester);
  await register(tester);
  final start = find.text("Let's Get Started");
  await tester.ensureVisible(start);
  await tester.tap(start);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.text('Corporate Action'), findsOneWidget);
  expect(
    find.text("The corporate events at investors' fingertips."),
    findsOneWidget,
  );
  final card = find.text('Corporate Action');
  await tester.ensureVisible(card);
  await tester.tap(card);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}
