import 'trigger_entry.dart';

/// The list filter that shows every trigger, labeled and unlabeled.
const allTriggerScrips = 'All';

/// Comparison key. Capital letters and surrounding spaces do not matter.
String triggerScripKey(String name) => name.trim().toLowerCase();

/// All is the list filter, so it cannot be stored on a trigger.
bool isReservedTriggerScrip(String name) =>
    triggerScripKey(name) == triggerScripKey(allTriggerScrips);

/// The saved spelling that matches [typed], or null when the text is new.
String? matchedTriggerScrip(List<String> names, String typed) {
  final key = triggerScripKey(typed);
  if (key.isEmpty || isReservedTriggerScrip(typed)) return null;
  for (final name in names) {
    if (triggerScripKey(name) == key) return name;
  }
  return null;
}

/// Names that contain [query]. An empty query returns every name.
List<String> filterTriggerScrips(List<String> names, String query) {
  final key = query.trim().toLowerCase();
  if (key.isEmpty) return [...names];
  return [
    for (final name in names)
      if (name.toLowerCase().contains(key)) name,
  ];
}

/// One menu name per Trigger Scrip. The first saved spelling is kept.
List<String> triggerScripChoices(Iterable<TriggerEntry> entries) {
  final seen = <String, String>{};
  for (final entry in entries) {
    final name = entry.scrip.trim();
    if (name.isEmpty || isReservedTriggerScrip(name)) continue;
    seen.putIfAbsent(triggerScripKey(name), () => name);
  }
  final names = seen.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

/// Triggers for the list dropdown. [allTriggerScrips] keeps the full list.
List<TriggerEntry> triggersInScrip(
  List<TriggerEntry> entries,
  String selected,
) {
  if (triggerScripKey(selected) == triggerScripKey(allTriggerScrips)) {
    return entries;
  }
  final key = triggerScripKey(selected);
  return [
    for (final entry in entries)
      if (triggerScripKey(entry.scrip) == key) entry,
  ];
}

/// First failing rule for the Trigger Scrip field, or null when it can be saved.
///
/// A new trigger must name a scrip. Edit may leave it blank, which keeps the
/// trigger visible only under All.
String? validateTriggerScrip(String text, {required bool requiredField}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    return requiredField ? 'Enter a Trigger Scrip.' : null;
  }
  if (isReservedTriggerScrip(trimmed)) {
    return 'All cannot be used as a Trigger Scrip.';
  }
  return null;
}

/// The spelling to store. An existing name keeps the spelling already saved.
String canonicalTriggerScrip(List<String> choices, String typed) {
  final trimmed = typed.trim();
  return matchedTriggerScrip(choices, trimmed) ?? trimmed;
}

/// Blank and All are unlabeled. The first spelling of any other name is kept.
String storedTriggerScrip(Object? raw, Map<String, String> spellings) {
  if (raw is! String) return '';
  final trimmed = raw.trim();
  if (trimmed.isEmpty || isReservedTriggerScrip(trimmed)) return '';
  final key = triggerScripKey(trimmed);
  return spellings.putIfAbsent(key, () => trimmed);
}
