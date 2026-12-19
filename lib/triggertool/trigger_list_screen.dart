import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/calendar_screen.dart';
import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import 'trigger_calendar_screen.dart';
import 'trigger_detail_sheet.dart';
import 'trigger_form_screen.dart';
import 'trigger_list_controller.dart';
import 'trigger_pass.dart';
import 'trigger_scrip.dart';
import 'trigger_search.dart';
import 'trigger_side_menu.dart';
import 'trigger_transfer.dart';

const triggerListIntro = 'List of Stock Triggers based on Technical Analysis';

void openTriggerList(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/trigger-list'),
      builder: (_) => const TriggerListScreen(),
    ),
  );
}

/// Stock Trigger List. Uses the app's trigger list, or [controller] in tests.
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
  String _selected = allTriggerScrips;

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
    final list = _list;
    if (!mounted || list == null) return;
    setState(() {
      final saved = list.takeSavedScrip();
      if (saved != null && _selected != allTriggerScrips) {
        _selected = saved.isEmpty ? allTriggerScrips : saved;
      }
      if (_selected != allTriggerScrips) {
        _selected =
            matchedTriggerScrip(triggerScripChoices(list.entries), _selected) ??
            allTriggerScrips;
      }
    });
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
    final choices = triggerScripChoices(list.entries);
    final selected =
        matchedTriggerScrip(choices, _selected) ?? allTriggerScrips;
    final inScrip = triggersInScrip(list.entries, selected);
    final visible = triggersMatching(inScrip, _search.text);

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
        email: context.watch<AuthController>().email ?? '',
      ),
      bottomNavigationBar: _TriggerListBar(
        onInsert: () => _openInsert(list, selected),
        onDashboard: () => openTriggerDashboard(context),
        onCalendar: () => presentTriggerCalendar(context),
        onExport: () => exportTriggers(context),
        onPortfolio: _openPersonalPortfolio,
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
              _ScripFilter(
                selected: selected,
                choices: choices,
                onSelected: (value) => setState(() => _selected = value),
                onDelete: selected == allTriggerScrips
                    ? null
                    : () => _deleteScrip(list, selected),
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
                  count: inScrip.length,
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
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPersonalPortfolio() async {
    final auth = context.read<AuthController>();
    final calendar = context.read<CalendarController>();
    await calendar.bind(uid: auth.uid, firebase: auth.firebaseActive);
    if (!mounted) return;
    calendar.show(CalendarView.month);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/calendar'),
        builder: (_) => const CalendarScreen(),
      ),
    );
  }

  void _openInsert(TriggerListController list, String selected) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TriggerFormScreen(
          list: list,
          now: widget.now,
          initialScrip: selected == allTriggerScrips ? null : selected,
        ),
      ),
    );
  }

  Future<void> _deleteScrip(TriggerListController list, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete triggers'),
        content: Text('This will delete every trigger in $name.'),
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
    if (confirmed != true || !mounted) return;
    final removed = triggersInScrip(list.entries, name);
    final calendar = _triggerCalendar(context);
    if (calendar != null) {
      await calendar.removeSeriesByIds([
        for (final entry in removed) triggerBuyId(entry.id),
      ]);
    }
    if (!mounted) return;
    await list.removeScrip(name);
    if (!mounted) return;
    setState(() => _selected = allTriggerScrips);
  }
}

/// Insert Trigger, Dashboard, Calendar, Export, and + Portfolio.
///
/// The icon sits above the label. A two-word label uses two lines.
class _TriggerListBar extends StatelessWidget {
  const _TriggerListBar({
    required this.onInsert,
    required this.onDashboard,
    required this.onCalendar,
    required this.onExport,
    required this.onPortfolio,
  });

  final VoidCallback onInsert;
  final VoidCallback onDashboard;
  final VoidCallback onCalendar;
  final VoidCallback onExport;
  final VoidCallback onPortfolio;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final teal = dark ? const Color(0xFF7EE0D6) : const Color(0xFF149A94);

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Row(
            children: [
              _TriggerListAction(
                icon: Icons.add,
                label: 'Insert Trigger',
                color: teal,
                onPressed: onInsert,
              ),
              _TriggerListAction(
                icon: Icons.insights_outlined,
                label: 'Dashboard',
                color: teal,
                onPressed: onDashboard,
              ),
              _TriggerListAction(
                icon: Icons.calendar_month_outlined,
                label: 'Calendar',
                color: teal,
                onPressed: onCalendar,
              ),
              _TriggerListAction(
                icon: Icons.download,
                label: 'Export',
                color: teal,
                onPressed: onExport,
              ),
              _TriggerListAction(
                icon: Icons.savings_outlined,
                label: '+ Portfolio',
                color: teal,
                onPressed: onPortfolio,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TriggerListAction extends StatelessWidget {
  const _TriggerListAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: color,
          minimumSize: const Size(0, 64),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 2),
            SizedBox(
              height: 26,
              width: double.infinity,
              child: Text(
                label.replaceFirst(' ', '\n'),
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TriggerCalendarController? _triggerCalendar(BuildContext context) {
  try {
    return context.read<TriggerCalendarController>();
  } on ProviderNotFoundException {
    return null;
  }
}

class _ScripFilter extends StatelessWidget {
  const _ScripFilter({
    required this.selected,
    required this.choices,
    required this.onSelected,
    required this.onDelete,
  });

  final String selected;
  final List<String> choices;
  final ValueChanged<String> onSelected;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = dark ? const Color(0xFF7EE0D6) : const Color(0xFF149A94);
    final line = dark ? const Color(0xFF3C4043) : const Color(0xFFE4E7EB);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _ScripTitle(),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SizedBox(
                  height: 34,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selected,
                        isExpanded: true,
                        isDense: true,
                        iconSize: 18,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: allTriggerScrips,
                            child: _ScripName(
                              name: allTriggerScrips,
                              iconColor: iconColor,
                            ),
                          ),
                          for (final name in choices)
                            DropdownMenuItem(
                              value: name,
                              child: _ScripName(
                                name: name,
                                iconColor: iconColor,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) onSelected(value);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(72, 34),
                maximumSize: const Size(110, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                visualDensity: VisualDensity.compact,
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(color: line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: onDelete,
              child: const Text('Delete'),
            ),
          ],
        ),
      ],
    );
  }
}

class _ScripTitle extends StatelessWidget {
  const _ScripTitle();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = dark
        ? const [Color(0xFFE8EAED), Color(0xFF7EE0D6)]
        : const [Color(0xFF1B2330), Color(0xFF2BBFB8)];
    return ShaderMask(
      shaderCallback: (bounds) {
        return LinearGradient(colors: colors)
            .createShader(Rect.fromLTWH(0, 0, bounds.width, bounds.height));
      },
      child: const Text(
        'Trigger Scrip',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          height: 1.1,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
    );
  }
}

class _ScripName extends StatelessWidget {
  const _ScripName({required this.name, required this.iconColor});

  final String name;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.savings_outlined, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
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
