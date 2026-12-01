import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../data/series_repository.dart';
import '../logic/series_edit.dart';
import '../models/buy_series.dart';
import 'trigger_file_store.dart';

/// Buy signals for the trigger calendar. They stay until Reset Calendar.
class TriggerSeriesRepository implements SeriesRepository {
  TriggerSeriesRepository({
    this.initial,
    Future<Directory> Function()? directory,
  }) : _directory = directory ?? triggerBuyDirectory;

  final List<BuySeries>? initial;
  final Future<Directory> Function() _directory;
  final _updates = StreamController<List<BuySeries>>.broadcast();
  List<BuySeries> _items = [];
  bool _ready = false;

  bool get _memoryOnly =>
      initial != null ||
      (identical(_directory, triggerBuyDirectory) && !triggerFilesAvailable);

  Future<void> load() async {
    if (_ready) return;
    _ready = true;
    final preset = initial;
    if (preset != null) {
      _items = List<BuySeries>.of(preset);
      return;
    }
    if (_memoryOnly) return;
    try {
      final file = await _file();
      if (!file.existsSync()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return;
      _items = [
        for (final item in decoded)
          if (item is Map)
            BuySeries.fromJson(
              (item['id'] as String?) ?? '',
              Map<String, dynamic>.from(item)..remove('id'),
            ),
      ].where((buy) => buy.id.isNotEmpty).toList();
    } catch (_) {
      _items = [];
    }
  }

  @override
  Stream<List<BuySeries>> watch() async* {
    await load();
    yield List<BuySeries>.unmodifiable(_items);
    yield* _updates.stream;
  }

  @override
  Future<void> saveNew(BuySeries series) async {
    await load();
    if (_items.any((item) => item.id == series.id)) return;
    _items = [..._items, series];
    await _persist();
  }

  @override
  Future<void> saveMany(List<BuySeries> series) async {
    if (series.isEmpty) return;
    await load();
    final known = _items.map((item) => item.id).toSet();
    final added = [
      for (final item in series)
        if (known.add(item.id)) item,
    ];
    if (added.isEmpty) return;
    _items = [..._items, ...added];
    await _persist();
  }

  @override
  Future<void> replaceAll(List<BuySeries> series) async {
    await load();
    _items = List<BuySeries>.of(series);
    await _persist();
  }

  @override
  Future<void> clearAll() async {
    await load();
    _items = [];
    await _persist();
  }

  @override
  Future<void> apply(String originalId, SeriesChange change) async {
    await load();
    final items = [..._items]..removeWhere((item) => item.id == originalId);
    if (!change.deleteOriginal && change.updated != null) {
      items.add(change.updated!);
    }
    if (change.created != null) items.add(change.created!);
    _items = items;
    await _persist();
  }

  Future<void> _persist() async {
    if (!_memoryOnly) {
      final file = await _file();
      if (_items.isEmpty) {
        if (file.existsSync()) await file.delete();
      } else {
        await file.writeAsString(
          jsonEncode([
            for (final item in _items) {'id': item.id, ...item.toJson()},
          ]),
        );
      }
    }
    _publish();
  }

  void _publish() {
    if (!_updates.isClosed) {
      _updates.add(List<BuySeries>.unmodifiable(_items));
    }
  }

  Future<File> _file() async {
    final dir = await _directory();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}trigger_buys.json');
  }
}

Future<Directory> triggerBuyDirectory() async {
  final root = await getApplicationDocumentsDirectory();
  return Directory('${root.path}${Platform.pathSeparator}trigger_tool');
}
