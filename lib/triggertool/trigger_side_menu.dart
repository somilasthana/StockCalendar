import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/account_screen.dart';
import '../state/calendar_controller.dart';
import '../state/theme_controller.dart';
import 'trigger_transfer.dart';

void showTriggerLater(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('On the way.')));
}

TriggerSideMenu triggerMenu(
  BuildContext context, {
  required String email,
  required VoidCallback onSeeTriggers,
  bool calendarViews = false,
  required VoidCallback onShowCalendar,
  required VoidCallback onReset,
  required VoidCallback onDashboard,
}) {
  return TriggerSideMenu(
    email: email,
    calendarViews: calendarViews,
    onSeeTriggers: onSeeTriggers,
    onImport: () => importTriggers(context),
    onExport: () => exportTriggers(context),
    onShowCalendar: onShowCalendar,
    onReset: onReset,
    onPersonal: () => showTriggerLater(context),
    onDashboard: onDashboard,
  );
}

class TriggerSideMenu extends StatelessWidget {
  const TriggerSideMenu({
    super.key,
    required this.email,
    required this.onSeeTriggers,
    required this.onImport,
    required this.onExport,
    required this.onShowCalendar,
    required this.onReset,
    required this.onPersonal,
    required this.onDashboard,
    this.calendarViews = false,
  });

  final String email;
  final VoidCallback onSeeTriggers;
  final VoidCallback onImport;
  final VoidCallback onExport;
  final VoidCallback onShowCalendar;
  final VoidCallback onReset;
  final VoidCallback onPersonal;
  final VoidCallback onDashboard;
  final bool calendarViews;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final scheme = Theme.of(context).colorScheme;
    final calendar = calendarViews ? context.watch<CalendarController>() : null;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: const Text('Home'),
                    onTap: () {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (navigator.canPop()) navigator.pop();
                      });
                    },
                  ),
                  const Divider(),
                  SwitchListTile(
                    secondary: Icon(
                      theme.mode == ThemeMode.dark
                          ? Icons.dark_mode
                          : Icons.light_mode,
                    ),
                    title: const Text('Dark theme'),
                    value: theme.mode == ThemeMode.dark,
                    onChanged: theme.setDark,
                  ),
                  const Divider(),
                  _link(
                    context,
                    Icons.savings_outlined,
                    'Personal Portfolio',
                    '/personal',
                  ),
                  _link(
                    context,
                    Icons.workspace_premium_outlined,
                    'Expert Pick',
                    '/expert-calendar',
                  ),
                  if (calendar != null) ...[
                    _view(
                      context,
                      calendar,
                      CalendarView.year,
                      Icons.calendar_view_month,
                      'Year',
                      scheme,
                    ),
                    _view(
                      context,
                      calendar,
                      CalendarView.month,
                      Icons.calendar_month,
                      'Month',
                      scheme,
                    ),
                    _view(
                      context,
                      calendar,
                      CalendarView.week,
                      Icons.view_week,
                      'Week',
                      scheme,
                    ),
                    _view(
                      context,
                      calendar,
                      CalendarView.day,
                      Icons.view_day,
                      'Day',
                      scheme,
                    ),
                    const Divider(),
                  ],
                  _action(
                    context,
                    Icons.list_alt_outlined,
                    'Add/See Triggers',
                    onSeeTriggers,
                  ),
                  _action(
                    context,
                    Icons.upload_file,
                    'Import Trigger',
                    onImport,
                  ),
                  _action(context, Icons.download, 'Export Trigger', onExport),
                  _action(
                    context,
                    Icons.calendar_month_outlined,
                    'Show Calendar',
                    onShowCalendar,
                  ),
                  _action(
                    context,
                    Icons.restart_alt,
                    'Reset Calendar',
                    onReset,
                  ),
                  _action(
                    context,
                    Icons.event_available_outlined,
                    'Add to Personal Calendar',
                    onPersonal,
                  ),
                  _action(
                    context,
                    Icons.insights_outlined,
                    'Dashboard',
                    onDashboard,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                child: Text(email.isEmpty ? '?' : email[0].toUpperCase()),
              ),
              title: const Text('Stock Calendar AI'),
              subtitle: Text(email.isEmpty ? 'Not signed in' : email),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const AccountScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _link(
    BuildContext context,
    IconData icon,
    String label,
    String route,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        leading: Icon(icon),
        title: Text(label),
        onTap: () {
          final navigator = Navigator.of(context);
          navigator.pop();
          navigator.pushNamed(route);
        },
      ),
    );
  }

  Widget _view(
    BuildContext context,
    CalendarController calendar,
    CalendarView view,
    IconData icon,
    String label,
    ColorScheme scheme,
  ) {
    final selected = calendar.view == view;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        selected: selected,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        selectedTileColor: scheme.primaryContainer,
        leading: Icon(icon),
        title: Text(label),
        onTap: () {
          calendar.show(view);
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        leading: Icon(icon),
        title: Text(label),
        onTap: () {
          Navigator.pop(context);
          onPressed();
        },
      ),
    );
  }
}
