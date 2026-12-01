import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/dates.dart';
import '../logic/recurrence.dart';
import '../models/buy_series.dart';
import '../screens/dashboard_screen.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import '../widgets/buy_sheet.dart';
import '../widgets/day_list_sheet.dart';
import '../widgets/day_view.dart';
import '../widgets/month_view.dart';
import '../widgets/week_view.dart';
import '../widgets/year_view.dart';
import 'trigger_series_repository.dart';
import 'trigger_list_screen.dart';
import 'trigger_side_menu.dart';

/// The trigger tool's own calendar. Buy signals stay here until Reset Calendar.
class TriggerCalendarController extends CalendarController {
  TriggerCalendarController(
    super.prefs,
    super.notifications,
  );
}

const nothingToShowOnTriggerCalendar =
    'Nothing to show. A buy is added here when a stock price goes above its trigger price.';

const triggerCalendarRoute = '/trigger-calendar';

/// Opens the trigger dashboard. Each buy signal is one share bought at its
/// trigger price and valued at the latest close.
void openTriggerDashboard(BuildContext context) {
  final calendar = context.read<TriggerCalendarController>();
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider<CalendarController>.value(
        value: calendar,
        child: const DashboardScreen(trigger: true),
      ),
    ),
  );
}

/// Opens the trigger calendar when it has buy signals.
Future<void> presentTriggerCalendar(
  BuildContext context, {
  bool fromCalendar = false,
}) async {
  final calendar = context.read<TriggerCalendarController>();
  if (calendar.series.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(nothingToShowOnTriggerCalendar),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (!fromCalendar || !context.mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
    return;
  }
  if (fromCalendar) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: triggerCalendarRoute),
      builder: (_) => ChangeNotifierProvider<CalendarController>.value(
        value: calendar,
        child: const TriggerCalendarScreen(),
      ),
    ),
  );
}

/// Removes every buy signal. Triggers marked done stay marked done.
Future<void> resetTriggerCalendar(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Reset Calendar'),
      content: const Text(
        'This will remove all entries, including repeats. Are you sure?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('No'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Yes'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final message = await context.read<TriggerCalendarController>().resetCalendar();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Reset Calendar'),
      content: Text(message ?? 'Every buy signal was removed.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

class TriggerCalendarScreen extends StatelessWidget {
  const TriggerCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<CalendarController>();
    final auth = context.watch<AuthController>();

    return Scaffold(
      appBar: AppBar(
        leading: const DrawerButton(),
        title: Text(calendar.title),
        actions: [
          IconButton(
            tooltip: 'Home',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.home_outlined),
          ),
          IconButton(
            tooltip: 'Previous',
            onPressed: () => calendar.shift(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Today',
            onPressed: calendar.goToToday,
            icon: const Icon(Icons.today_outlined),
          ),
          IconButton(
            tooltip: 'Next',
            onPressed: () => calendar.shift(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      drawer: triggerMenu(
        context,
        email: auth.email ?? '',
        onSeeTriggers: () => openTriggerList(context),
        calendarViews: true,
        onShowCalendar: () => presentTriggerCalendar(context, fromCalendar: true),
        onReset: () => resetTriggerCalendar(context),
        onDashboard: () => openTriggerDashboard(context),
      ),
      body: Column(
        children: [
          if (calendar.loading) const LinearProgressIndicator(),
          if (calendar.error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(calendar.error!),
            ),
          Expanded(child: _body(context, calendar)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, CalendarController calendar) {
    final page = switch (calendar.view) {
      CalendarView.month => MonthView(
        visible: calendar.selected,
        selected: calendar.selected,
        series: calendar.series,
        onDay: (day) => _openDay(context, day),
        onMonth: calendar.select,
      ),
      CalendarView.week => WeekView(
        selected: calendar.selected,
        series: calendar.series,
        onDay: (day) => _openDay(context, day),
      ),
      CalendarView.day => DayView(
        selected: calendar.selected,
        series: calendar.series,
        onOpenBuy: (series) =>
            showBuySheet(context, day: calendar.selected, existing: series),
      ),
      CalendarView.year => YearView(
        year: calendar.selected.year,
        onMonth: (year, month) {
          final today = dateOnly(DateTime.now());
          final day = today.year == year && today.month == month
              ? today
              : DateTime(year, month, 1);
          calendar.select(day, open: CalendarView.month);
        },
        onDay: (day) => calendar.select(day, open: CalendarView.month),
      ),
    };
    if (calendar.view == CalendarView.month) return page;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity > 250) calendar.shift(-1);
        if (velocity < -250) calendar.shift(1);
      },
      child: page,
    );
  }

  void _openDay(BuildContext context, DateTime day) {
    if (isWeekend(day)) return;
    final calendar = context.read<CalendarController>();
    calendar.select(day);
    if (buysOn(calendar.series, day).isEmpty) return;
    showDayList(context, day: day);
  }
}

/// A trigger calendar for tests and app startup. [initial] skips the phone file.
Future<TriggerCalendarController> openTriggerCalendar({
  required TriggerCalendarController calendar,
  List<BuySeries>? initial,
}) async {
  await calendar.bindIsolated(
    TriggerSeriesRepository(initial: initial),
  );
  return calendar;
}
