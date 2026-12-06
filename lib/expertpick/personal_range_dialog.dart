import 'package:flutter/material.dart';

import '../data/nse_holidays.dart';
import '../logic/dates.dart';

/// Start and end dates chosen for a personal portfolio.
class PortfolioRange {
  const PortfolioRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;
}

/// Day, month, and year menus. Returns null when the dialog is dismissed.
Future<PortfolioRange?> showPersonalPortfolioDialog(
  BuildContext context, {
  required DateTime today,
}) {
  return showDialog<PortfolioRange>(
    context: context,
    builder: (context) => _PortfolioDialog(today: dateOnly(today)),
  );
}

class _PortfolioDialog extends StatefulWidget {
  const _PortfolioDialog({required this.today});

  final DateTime today;

  @override
  State<_PortfolioDialog> createState() => _PortfolioDialogState();
}

class _DateParts {
  _DateParts(DateTime date)
    : day = date.day,
      month = date.month,
      year = _year(date.year);

  int day;
  int month;
  int year;

  DateTime get date => DateTime(year, month, day);

  void clampDay() {
    final last = daysInMonth(year, month);
    if (day > last) day = last;
  }
}

int _year(int year) {
  if (year < firstPortfolioYear) return firstPortfolioYear;
  if (year > lastPortfolioYear) return lastPortfolioYear;
  return year;
}

class _PortfolioDialogState extends State<_PortfolioDialog> {
  late final _DateParts _start;
  late final _DateParts _end;
  String? _error;

  @override
  void initState() {
    super.initState();
    final today = widget.today;
    _start = _DateParts(today);
    final nextYear = today.year + 1;
    if (nextYear <= lastPortfolioYear) {
      final last = daysInMonth(nextYear, today.month);
      final day = today.day > last ? last : today.day;
      _end = _DateParts(DateTime(nextYear, today.month, day));
    } else {
      _end = _DateParts(DateTime(lastPortfolioYear, 12, 31));
    }
  }

  void _add() {
    _start.clampDay();
    _end.clampDay();
    if (_end.date.isBefore(_start.date)) {
      setState(() {
        _error = 'The end date is before the start date.';
      });
      return;
    }
    Navigator.pop(
      context,
      PortfolioRange(start: _start.date, end: _end.date),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add to Personal Portfolio',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            _row('Start Date', _start),
            const SizedBox(height: 14),
            _row('End Date', _end),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton(
                onPressed: _add,
                child: const Text('Add'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, _DateParts parts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 8),
        Row(
          children: [
            _menu(
              value: parts.day,
              items: [
                for (var day = 1; day <= daysInMonth(parts.year, parts.month); day++)
                  day,
              ],
              label: (value) => '$value',
              onChanged: (value) => setState(() {
                parts.day = value;
                _error = null;
              }),
            ),
            const SizedBox(width: 8),
            _menu(
              value: parts.month,
              items: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
              label: (value) => monthShort[value - 1],
              onChanged: (value) => setState(() {
                parts.month = value;
                parts.clampDay();
                _error = null;
              }),
            ),
            const SizedBox(width: 8),
            _menu(
              value: parts.year,
              items: [
                for (
                  var year = firstPortfolioYear;
                  year <= lastPortfolioYear;
                  year++
                )
                  year,
              ],
              label: (value) => '$value',
              onChanged: (value) => setState(() {
                parts.year = value;
                parts.clampDay();
                _error = null;
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _menu({
    required int value,
    required List<int> items,
    required String Function(int value) label,
    required ValueChanged<int> onChanged,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(4),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            isExpanded: true,
            value: items.contains(value) ? value : items.last,
            items: [
              for (final item in items)
                DropdownMenuItem(value: item, child: Text(label(item))),
            ],
            onChanged: (next) {
              if (next != null) onChanged(next);
            },
          ),
        ),
      ),
    );
  }
}

/// One investment date. Years stay on the personal-portfolio range.
Future<DateTime?> showInvestmentDateDialog(
  BuildContext context, {
  required DateTime today,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (context) => _InvestmentDateDialog(today: dateOnly(today)),
  );
}

class _InvestmentDateDialog extends StatefulWidget {
  const _InvestmentDateDialog({required this.today});

  final DateTime today;

  @override
  State<_InvestmentDateDialog> createState() => _InvestmentDateDialogState();
}

class _InvestmentDateDialogState extends State<_InvestmentDateDialog> {
  late final _DateParts _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    _date = _DateParts(widget.today);
  }

  void _add() {
    _date.clampDay();
    if (_date.date.isAfter(widget.today)) {
      setState(() {
        _error = 'The investment date is after today.';
      });
      return;
    }
    Navigator.pop(context, _date.date);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add to Personal Portfolio',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            const Text('Investment Date'),
            const SizedBox(height: 8),
            Row(
              children: [
                _menu(
                  value: _date.day,
                  items: [
                    for (
                      var day = 1;
                      day <= daysInMonth(_date.year, _date.month);
                      day++
                    )
                      day,
                  ],
                  label: (value) => '$value',
                  onChanged: (value) => setState(() {
                    _date.day = value;
                    _error = null;
                  }),
                ),
                const SizedBox(width: 8),
                _menu(
                  value: _date.month,
                  items: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
                  label: (value) => monthShort[value - 1],
                  onChanged: (value) => setState(() {
                    _date.month = value;
                    _date.clampDay();
                    _error = null;
                  }),
                ),
                const SizedBox(width: 8),
                _menu(
                  value: _date.year,
                  items: [
                    for (
                      var year = firstPortfolioYear;
                      year <= lastPortfolioYear;
                      year++
                    )
                      year,
                  ],
                  label: (value) => '$value',
                  onChanged: (value) => setState(() {
                    _date.year = value;
                    _date.clampDay();
                    _error = null;
                  }),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton(onPressed: _add, child: const Text('Add')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu({
    required int value,
    required List<int> items,
    required String Function(int value) label,
    required ValueChanged<int> onChanged,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(4),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            isExpanded: true,
            value: items.contains(value) ? value : items.last,
            items: [
              for (final item in items)
                DropdownMenuItem(value: item, child: Text(label(item))),
            ],
            onChanged: (next) {
              if (next != null) onChanged(next);
            },
          ),
        ),
      ),
    );
  }
}
