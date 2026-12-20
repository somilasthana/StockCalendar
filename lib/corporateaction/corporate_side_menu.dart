import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/account_screen.dart';
import '../state/theme_controller.dart';

class CorporateSideMenu extends StatelessWidget {
  const CorporateSideMenu({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final scheme = Theme.of(context).colorScheme;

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
                  _link(context, Icons.bolt, 'Auto Trigger', '/trigger-tool'),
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
}
