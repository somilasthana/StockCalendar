import 'package:flutter/foundation.dart';

import 'trigger_entry.dart';
import 'trigger_file_store.dart';
import 'trigger_scrip.dart';

/// The saved triggers. Add, edit, and delete write the phone file.
class TriggerListController extends ChangeNotifier {
  TriggerListController({List<TriggerEntry> entries = const [], this.store})
    : _entries = List<TriggerEntry>.of(entries);

  final List<TriggerEntry> _entries;
  final TriggerStore? store;
  String? _savedScrip;
  bool _hasSavedScrip = false;

  List<TriggerEntry> get entries => List.unmodifiable(_entries);

  int get count => _entries.length;

  Future<void> load() async {
    final savedStore = store;
    if (savedStore == null) return;
    final saved = await savedStore.read();
    _entries
      ..clear()
      ..addAll(saved);
    notifyListeners();
  }

  Future<String?> add(TriggerEntry entry) async {
    _remember(entry.scrip);
    final error = await _commit([..._entries, entry]);
    if (error != null) _forget();
    return error;
  }

  Future<String?> update(TriggerEntry entry) async {
    final index = _entries.indexWhere((item) => item.id == entry.id);
    if (index < 0) return 'The trigger could not be saved.';
    final next = List<TriggerEntry>.of(_entries);
    next[index] = entry;
    _remember(entry.scrip);
    final error = await _commit(next);
    if (error != null) _forget();
    return error;
  }

  /// The Trigger Scrip stored by the last successful add or edit.
  ///
  /// Empty means the trigger was left unlabeled. Null means nothing was saved
  /// since the previous read.
  String? takeSavedScrip() {
    if (!_hasSavedScrip) return null;
    final saved = _savedScrip ?? '';
    _forget();
    return saved;
  }

  void _remember(String scrip) {
    _savedScrip = scrip;
    _hasSavedScrip = true;
  }

  void _forget() {
    _hasSavedScrip = false;
    _savedScrip = null;
  }

  /// Removes every trigger in [scrip]. Another scrip with the same stocks stays.
  Future<List<TriggerEntry>> removeScrip(String scrip) async {
    final key = triggerScripKey(scrip);
    if (key.isEmpty) return const [];
    final removed = [
      for (final entry in _entries)
        if (triggerScripKey(entry.scrip) == key) entry,
    ];
    if (removed.isEmpty) return const [];
    await _commit([
      for (final entry in _entries)
        if (triggerScripKey(entry.scrip) != key) entry,
    ]);
    return removed;
  }

  /// Removes the tapped row only. Another row with the same symbol stays.
  Future<void> remove(String id) async {
    final next = _entries.where((entry) => entry.id != id).toList();
    if (next.length == _entries.length) return;
    await _commit(next);
  }

  Future<String?> replace(List<TriggerEntry> entries) {
    return _commit(entries);
  }

  Future<String?> _commit(List<TriggerEntry> next) async {
    final savedStore = store;
    if (savedStore != null) {
      final error = await savedStore.write(next);
      if (error != null) return error;
    }
    _entries
      ..clear()
      ..addAll(next);
    notifyListeners();
    return null;
  }
}
