import 'package:flutter/material.dart';

import '../logic/dates.dart';
import '../theme/calendar_theme.dart';

class DayNumber extends StatelessWidget {
  const DayNumber({
    super.key,
    required this.date,
    required this.today,
    this.selected = false,
    this.muted = false,
    this.size = 28,
    this.fontSize = 12,
  });

  final DateTime date;
  final DateTime today;
  final bool selected;
  final bool muted;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = calendarColors(context);
    final weekend = isWeekend(date);
    final isToday = dateOnly(date) == dateOnly(today);
    final Color foreground;
    if (isToday) {
      foreground = colors.onToday;
    } else if (muted) {
      foreground = colors.outside;
    } else if (weekend) {
      foreground = colors.weekend;
    } else {
      foreground = Theme.of(context).colorScheme.onSurface;
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isToday ? colors.today : null,
        shape: BoxShape.circle,
        border: !isToday && selected
            ? Border.all(color: colors.selected, width: 1.5)
            : null,
      ),
      child: Text(
        '${date.day}',
        style: TextStyle(
          color: foreground,
          fontSize: fontSize,
          fontWeight: isToday ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

const lumpSumAccent = Color(0xFFE09B1C);

class StockChip extends StatelessWidget {
  const StockChip({
    super.key,
    required this.name,
    this.onTap,
    this.fontSize = 10,
    this.maxLines = 2,
    this.marked = false,
  });

  final String name;
  final VoidCallback? onTap;
  final double fontSize;
  final int maxLines;

  /// Amber chip with a rupee mark. Personal Calendar uses this for a lump sum.
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final colors = calendarColors(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = marked
        ? (dark ? const Color(0xFF3D2E12) : const Color(0xFFFFF3D6))
        : colors.chipBackground;
    final foreground = marked
        ? (dark ? const Color(0xFFF6D48A) : const Color(0xFF8A5A00))
        : colors.chipForeground;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                if (marked) ...[
                  Icon(
                    Icons.currency_rupee,
                    size: fontSize + 2,
                    color: foreground,
                  ),
                  const SizedBox(width: 2),
                ],
                Flexible(
                  child: Text(
                    name,
                    maxLines: maxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: fontSize,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WeekdayHeader extends StatelessWidget {
  const WeekdayHeader({
    super.key,
    this.labels = const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    this.larger = false,
  });

  final List<String> labels;
  final bool larger;

  @override
  Widget build(BuildContext context) {
    final colors = calendarColors(context);
    final style = Theme.of(context).textTheme.labelMedium;
    final size = (style?.fontSize ?? 12) + (larger ? 2 : 0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (var index = 0; index < 7; index++)
            Expanded(
              child: Text(
                labels[index],
                textAlign: TextAlign.center,
                style: style?.copyWith(
                  fontSize: size,
                  color: index >= 5 ? colors.weekend : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
