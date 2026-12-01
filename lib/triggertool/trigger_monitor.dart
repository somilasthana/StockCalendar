import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../services/yahoo_price_service.dart';
import '../state/auth_controller.dart';
import 'trigger_file_store.dart';
import 'trigger_list_controller.dart';
import 'trigger_calendar_screen.dart';
import 'trigger_pass.dart';
import 'trigger_schedule.dart';

/// Runs the India-time price checks while the app is open, and catches up
/// the latest missed check when the app is opened again.
class TriggerMonitor extends StatefulWidget {
  const TriggerMonitor({super.key, required this.child});

  final Widget child;

  @override
  State<TriggerMonitor> createState() => _TriggerMonitorState();
}

class _TriggerMonitorState extends State<TriggerMonitor>
    with WidgetsBindingObserver {
  YahooPriceService? _prices;
  final _notifications = NotificationService();
  Timer? _timer;
  bool _busy = false;
  bool _closed = false;
  AuthController? _auth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!triggerFilesAvailable) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _kick();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!triggerFilesAvailable) return;
    final auth = context.read<AuthController>();
    if (identical(_auth, auth)) return;
    _auth?.removeListener(_onAuth);
    _auth = auth;
    auth.addListener(_onAuth);
  }

  void _onAuth() => _kick();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _kick();
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    _auth?.removeListener(_onAuth);
    WidgetsBinding.instance.removeObserver(this);
    _prices?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  void _kick() {
    if (!triggerFilesAvailable || _closed || _busy) return;
    _busy = true;
    unawaited(
      _run().whenComplete(() {
        _busy = false;
        if (!_closed) _arm();
      }),
    );
  }

  Future<void> _run() async {
    try {
      while (!_closed && await _runDue()) {}
    } catch (_) {}
  }

  void _arm() {
    _timer?.cancel();
    final next = nextTriggerInstant(DateTime.now().toUtc());
    var wait = next.difference(DateTime.now().toUtc());
    if (wait < const Duration(seconds: 1)) {
      wait = const Duration(seconds: 1);
    }
    _timer = Timer(wait, _kick);
  }

  Future<bool> _runDue() async {
    if (_closed || !mounted) return false;
    final auth = context.read<AuthController>();
    final uid = auth.uid;
    if (uid == null) return false;
    final triggers = context.read<TriggerListController>();
    final buys = context.read<TriggerCalendarController>();
    if (_closed) return false;
    final prefs = await SharedPreferences.getInstance();
    final due = dueTriggerSlot(
      nowUtc: DateTime.now().toUtc(),
      lastCompletedKey: prefs.getString(triggerLastSlotPref),
    );
    if (due == null) return false;
    await triggers.load();
    final pass = await runTriggerPass(
      entries: triggers.entries,
      indiaToday: due.day,
      fetchPrice: (_prices ??= YahooPriceService()).latestClose,
      pauseBetweenTries: () => Future<void>.delayed(randomRetryDelay()),
    );
    final saved = <String>{};
    for (final hit in pass.hits) {
      final error = await buys.addTriggerBuy(hit.buy);
      if (error == null) saved.add(hit.entry.id);
    }
    await triggers.load();
    await triggers.replace([
      for (final entry in triggers.entries)
        if (saved.contains(entry.id)) entry.copyWith(done: true) else entry,
    ]);
    await NotificationService.ensureReady();
    for (final hit in pass.hits) {
      if (!saved.contains(hit.entry.id)) continue;
      await _notifications.showNow(title: hit.notice.title, body: hit.notice.body);
    }
    for (final notice in pass.failures) {
      await _notifications.showNow(title: notice.title, body: notice.body);
    }
    await prefs.setString(triggerLastSlotPref, due.key);
    return true;
  }
}
