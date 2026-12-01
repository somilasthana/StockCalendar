import 'package:flutter/material.dart';

import 'trigger_entry.dart';
import 'trigger_form_screen.dart';
import 'trigger_list_controller.dart';

Future<void> showTriggerDetail(
  BuildContext context, {
  required TriggerEntry entry,
  required TriggerListController list,
  DateTime Function()? now,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        TriggerDetailSheet(entry: entry, list: list, now: now),
  );
}

class TriggerDetailSheet extends StatelessWidget {
  const TriggerDetailSheet({
    super.key,
    required this.entry,
    required this.list,
    this.now,
  });

  final TriggerEntry entry;
  final TriggerListController list;
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 0, 12, 12 + bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.symbol,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: () {
                  final navigator = Navigator.of(context);
                  final current = entry;
                  final triggers = list;
                  final clock = now;
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => TriggerFormScreen(
                        list: triggers,
                        existing: current,
                        now: clock,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          Text(entry.name, style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          Text(entry.stopLossLabel, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text(entry.targetLabel, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text(entry.triggerPriceLabel, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text(entry.triggerDateLabel, style: theme.textTheme.bodyLarge),
          if (entry.done) ...[
            const SizedBox(height: 8),
            Text('Added to calendar', style: theme.textTheme.bodyLarge),
          ],
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _confirmDelete(context),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('Are you sure?'),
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
    await list.remove(entry.id);
    if (!context.mounted) return;
    Navigator.pop(context);
  }
}
