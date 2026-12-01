import 'package:flutter/material.dart';

import '../logic/dates.dart';
import '../widgets/calendar_bits.dart';

/// A weekday on or after [today]. Earlier days and weekends stay closed.
bool canChooseTriggerDate(DateTime date, DateTime today) {
  final day = dateOnly(date);
  if (day.isBefore(dateOnly(today))) return false;
  if (isWeekend(day)) return false;
  return true;
}

/// Month calendar for a trigger date. Always opens on today's month.
///
/// Returns the chosen day, or null when dismissed. The previously saved day
/// is not highlighted.
Future<DateTime?> showTriggerDatePicker(
  BuildContext context, {
  required DateTime today,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (context) => _TriggerDateDialog(today: dateOnly(today)),
  );
}

class _TriggerDateDialog extends StatefulWidget {
  const _TriggerDateDialog({required this.today});

  final DateTime today;

  @override
  State<_TriggerDateDialog> createState() => _TriggerDateDialogState();
}

class _TriggerDateDialogState extends State<_TriggerDateDialog> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.today.year, widget.today.month, 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(_month.year, _month.month, 1);
    final gridStart = startOfWeek(first);
    final days = [
      for (var index = 0; index < 42; index++) addDays(gridStart, index),
    ];

    return Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Choose a trigger date',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => setState(() {
                    _month = DateTime(_month.year, _month.month - 1, 1);
                  }),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    monthTitle(_month),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: () => setState(() {
                    _month = DateTime(_month.year, _month.month + 1, 1);
                  }),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const WeekdayHeader(),
            for (var row = 0; row < 6; row++)
              Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(child: _dayButton(days[row * 7 + column])),
                ],
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayButton(DateTime date) {
    final inMonth = date.month == _month.month && date.year == _month.year;
    final past = dateOnly(date).isBefore(widget.today);
    final enabled = canChooseTriggerDate(date, widget.today) && inMonth;
    final showToday = enabled && dateOnly(date) == widget.today;

    return InkWell(
      onTap: enabled ? () => Navigator.pop(context, dateOnly(date)) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: DayNumber(
          date: date,
          today: showToday ? widget.today : DateTime(1900),
          muted: !inMonth || past,
          size: 36,
          fontSize: 14,
        ),
      ),
    );
  }
}
