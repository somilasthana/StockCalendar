import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import 'trigger_calendar_screen.dart';
import 'trigger_detail_sheet.dart';
import 'trigger_form_screen.dart';
import 'trigger_list_controller.dart';
import 'trigger_search.dart';
import 'trigger_side_menu.dart';

const triggerListIntro =
    'List of Stock Triggers based on Technical Analysis proving Trigger and Target price including Stoploss';

void openTriggerList(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/trigger-list'),
      builder: (_) => const TriggerListScreen(),
    ),
  );
}

/// Add/See Triggers. Uses the app's trigger list, or [controller] in tests.
class TriggerListScreen extends StatefulWidget {
  const TriggerListScreen({super.key, this.controller, this.now});

  final TriggerListController? controller;

  /// Clock passed into the add and edit form. Tests pin this.
  final DateTime Function()? now;

  @override
  State<TriggerListScreen> createState() => _TriggerListScreenState();
}

class _TriggerListScreenState extends State<TriggerListScreen> {
  TriggerListController? _list;
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = widget.controller ?? context.read<TriggerListController>();
    if (identical(_list, next)) return;
    _list?.removeListener(_onList);
    _list = next;
    _list!.addListener(_onList);
    _list!.load();
  }

  void _onList() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _list?.removeListener(_onList);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    if (list == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final email = context.watch<AuthController>().email ?? '';
    final visible = triggersMatching(list.entries, _search.text);

    return Scaffold(
      appBar: AppBar(
        leading: const DrawerButton(),
        title: Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w500),
            children: [
              const TextSpan(text: 'Stock '),
              TextSpan(
                text: 'Trigger List',
                style: TextStyle(color: theme.colorScheme.primary),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Home',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.home_outlined),
          ),
        ],
      ),
      drawer: triggerMenu(
        context,
        email: email,
        onSeeTriggers: () {},
        onShowCalendar: () => presentTriggerCalendar(context),
        onReset: () => resetTriggerCalendar(context),
        onDashboard: () => openTriggerDashboard(context),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                triggerListIntro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search stock...',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _TriggerFrame(
                  count: list.count,
                  child: ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: visible.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: scheme.outlineVariant),
                    itemBuilder: (context, index) {
                      final entry = visible[index];
                      return _TriggerRow(
                        symbol: entry.symbol,
                        summary: entry.summary,
                        done: entry.done,
                        onTap: () => showTriggerDetail(
                          context,
                          entry: entry,
                          list: list,
                          now: widget.now,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            TriggerFormScreen(list: list, now: widget.now),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 14,
                    ),
                  ),
                  child: const Text('Insert new trigger'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TriggerFrame extends StatelessWidget {
  const _TriggerFrame({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final border = scheme.outlineVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Text(
                'Number of Stocks: $count',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Divider(height: 1, color: border),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _TriggerRow extends StatelessWidget {
  const _TriggerRow({
    required this.symbol,
    required this.summary,
    required this.done,
    required this.onTap,
  });

  final String symbol;
  final String summary;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.bolt, color: scheme.primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    symbol,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (done)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  'Done',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
