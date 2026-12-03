import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/account_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/ledger_screen.dart';
import '../state/calendar_controller.dart';
import '../state/theme_controller.dart';

class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.email,
    required this.onImport,
    required this.onExport,
    required this.onReset,
    this.onSelectView,
  });

  final String email;
  final VoidCallback onImport;
  final VoidCallback onExport;
  final VoidCallback onReset;

  /// Set on the landing page, where choosing a view also opens the calendar.
  final void Function(CalendarView view)? onSelectView;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final calendar = context.watch<CalendarController>();
    final scheme = Theme.of(context).colorScheme;

    return Drawer(
      child: SafeArea(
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
            _item(
              context,
              calendar,
              CalendarView.year,
              Icons.calendar_view_month,
              'Year',
              scheme,
            ),
            _item(
              context,
              calendar,
              CalendarView.month,
              Icons.calendar_month,
              'Month',
              scheme,
            ),
            _item(
              context,
              calendar,
              CalendarView.week,
              Icons.view_week,
              'Week',
              scheme,
            ),
            _item(
              context,
              calendar,
              CalendarView.day,
              Icons.view_day,
              'Day',
              scheme,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                leading: const Icon(Icons.upload_file),
                title: const Text('Import'),
                onTap: () {
                  Navigator.pop(context);
                  onImport();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                leading: const Icon(Icons.download),
                title: const Text('Export'),
                onTap: () {
                  Navigator.pop(context);
                  onExport();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                leading: const Icon(Icons.insights_outlined),
                title: const Text('Dashboard'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DashboardScreen()),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                leading: const Icon(Icons.history),
                title: const Text('Retro'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LedgerScreen()),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                leading: const Icon(Icons.restart_alt),
                title: const Text('Reset Calendar'),
                onTap: () {
                  Navigator.pop(context);
                  onReset();
                },
              ),
            ),
            const Divider(),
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
                  MaterialPageRoute(builder: (_) => const AccountScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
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
          final open = onSelectView;
          Navigator.pop(context);
          if (open != null) {
            open(view);
            return;
          }
          calendar.show(view);
        },
      ),
    );
  }
}
