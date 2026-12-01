import 'package:flutter/foundation.dart';

import 'trigger_entry.dart';
import 'trigger_file_store.dart';

/// The saved triggers. Add, edit, and delete write the phone file.
class TriggerListController extends ChangeNotifier {
  TriggerListController({
    List<TriggerEntry> entries = const [],
    this.store,
  }) : _entries = List<TriggerEntry>.of(entries);

  final List<TriggerEntry> _entries;
  final TriggerStore? store;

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
    return _commit([..._entries, entry]);
  }

  Future<String?> update(TriggerEntry entry) async {
    final index = _entries.indexWhere((item) => item.id == entry.id);
    if (index < 0) return 'The trigger could not be saved.';
    final next = List<TriggerEntry>.of(_entries);
    next[index] = entry;
    return _commit(next);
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
