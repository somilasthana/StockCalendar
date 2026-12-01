import '../logic/dates.dart';

/// Saved clock of the last finished check. `yyyy-MM-ddTHH:mm` in India.
const triggerLastSlotPref = 'trigger_last_slot';

/// Weekday price checks, India time. Saturday and Sunday are skipped.
const triggerClocks = <(int, int)>[
  (9, 30),
  (11, 30),
  (13, 30),
  (15, 15),
];

/// One India-time check.
class TriggerSlot {
  const TriggerSlot({
    required this.day,
    required this.hour,
    required this.minute,
  });

  final DateTime day;
  final int hour;
  final int minute;

  String get key {
    final hourText = hour.toString().padLeft(2, '0');
    final minuteText = minute.toString().padLeft(2, '0');
    return '${formatIsoDate(day)}T$hourText:$minuteText';
  }
}

/// The latest weekday slot that has already started and has not been finished.
///
/// A phone that opens after several clocks have passed runs only that latest
/// one. Slots from an earlier day are left behind.
TriggerSlot? dueTriggerSlot({
  required DateTime nowUtc,
  required String? lastCompletedKey,
}) {
  final utc = nowUtc.toUtc();
  final day = indiaDate(utc);
  if (isWeekend(day)) return null;
  TriggerSlot? latest;
  for (final clock in triggerClocks) {
    final slot = TriggerSlot(day: day, hour: clock.$1, minute: clock.$2);
    if (!utc.isBefore(indiaInstant(day, slot.hour, slot.minute))) {
      latest = slot;
    }
  }
  if (latest == null) return null;
  final finished = lastCompletedKey;
  if (finished != null && finished.compareTo(latest.key) >= 0) return null;
  return latest;
}

/// The next India-time slot strictly after [nowUtc], skipping the weekend.
DateTime nextTriggerInstant(DateTime nowUtc) {
  final utc = nowUtc.toUtc();
  var day = indiaDate(utc);
  for (var step = 0; step < 14; step++) {
    if (!isWeekend(day)) {
      for (final clock in triggerClocks) {
        final at = indiaInstant(day, clock.$1, clock.$2);
        if (at.isAfter(utc)) return at;
      }
    }
    day = addDays(day, 1);
  }
  return indiaInstant(addDays(indiaDate(utc), 3), 9, 30);
}
