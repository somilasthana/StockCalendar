import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'corporateaction/corporate_landing_screen.dart';
import 'expertpick/expert_calendar_scope.dart';
import 'screens/login_screen.dart';
import 'screens/personal_landing_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/notification_service.dart';
import 'state/auth_controller.dart';
import 'state/calendar_controller.dart';
import 'state/theme_controller.dart';
import 'theme/calendar_theme.dart';
import 'triggertool/trigger_calendar_screen.dart';
import 'triggertool/trigger_landing_screen.dart';
import 'triggertool/trigger_file_store.dart';
import 'triggertool/trigger_list_controller.dart';
import 'triggertool/trigger_monitor.dart';
import 'triggertool/trigger_series_repository.dart';

class MyStockApp extends StatelessWidget {
  const MyStockApp({
    super.key,
    required this.theme,
    required this.auth,
    required this.calendar,
    this.triggers,
    this.triggerCalendar,
  });

  final ThemeController theme;
  final AuthController auth;
  final CalendarController calendar;
  final TriggerListController? triggers;
  final TriggerCalendarController? triggerCalendar;

  @override
  Widget build(BuildContext context) {
    return _TriggerHost(
      theme: theme,
      auth: auth,
      calendar: calendar,
      triggers: triggers,
      triggerCalendar: triggerCalendar,
    );
  }
}

class _TriggerHost extends StatefulWidget {
  const _TriggerHost({
    required this.theme,
    required this.auth,
    required this.calendar,
    required this.triggers,
    required this.triggerCalendar,
  });

  final ThemeController theme;
  final AuthController auth;
  final CalendarController calendar;
  final TriggerListController? triggers;
  final TriggerCalendarController? triggerCalendar;

  @override
  State<_TriggerHost> createState() => _TriggerHostState();
}

class _TriggerHostState extends State<_TriggerHost> {
  TriggerListController? _owned;
  TriggerCalendarController? _ownedCalendar;

  TriggerListController get _triggers => widget.triggers ?? _owned!;

  TriggerCalendarController? get _triggerCalendar =>
      widget.triggerCalendar ?? _ownedCalendar;

  @override
  void initState() {
    super.initState();
    if (widget.triggers == null) {
      _owned = TriggerListController(store: TriggerFileStore());
    }
    if (widget.triggerCalendar == null) {
      _openOwnedCalendar();
    }
  }

  Future<void> _openOwnedCalendar() async {
    final prefs = await SharedPreferences.getInstance();
    final calendar = TriggerCalendarController(prefs, NotificationService());
    await calendar.bindIsolated(TriggerSeriesRepository());
    if (!mounted) {
      calendar.dispose();
      return;
    }
    setState(() => _ownedCalendar = calendar);
  }

  @override
  void dispose() {
    _owned?.dispose();
    _ownedCalendar?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.theme),
        ChangeNotifierProvider.value(value: widget.auth),
        ChangeNotifierProvider.value(value: widget.calendar),
        ChangeNotifierProvider.value(value: _triggers),
        if (_triggerCalendar != null)
          ChangeNotifierProvider<TriggerCalendarController>.value(
            value: _triggerCalendar!,
          ),
      ],
      child: TriggerMonitor(
        child: Consumer<ThemeController>(
          builder: (context, themeController, _) {
            return MaterialApp(
              title: 'Stock Calendar AI',
              debugShowCheckedModeBanner: false,
              theme: buildLightTheme(),
              darkTheme: buildDarkTheme(),
              themeMode: themeController.mode,
              home: const RootScreen(),
              routes: {
                '/personal': (_) => const PersonalLandingScreen(),
                '/trigger-tool': (_) => const TriggerLandingScreen(),
                '/corporate-action': (_) => const CorporateLandingScreen(),
                '/expert-calendar': (context) => ExpertCalendarScope(
                  personal: context.read<CalendarController>(),
                  landingOnly: true,
                ),
              },
            );
          },
        ),
      ),
    );
  }
}

class RootScreen extends StatelessWidget {
  const RootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (auth.restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.uid == null) return const LoginScreen();
    if (auth.needsIntro) return const WelcomeScreen();
    return const HomeScreen();
  }
}
