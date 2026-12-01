import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'trigger_entry.dart';

/// Widget tests have no application folder. Skip the real file there.
bool get triggerFilesAvailable {
  final binding = WidgetsBinding.instance.runtimeType.toString();
  return !binding.contains('Test');
}

/// Reads and writes the trigger list as one JSON file on the phone.
abstract class TriggerStore {
  Future<List<TriggerEntry>> read();
  Future<String?> write(List<TriggerEntry> entries);
}

class TriggerFileStore implements TriggerStore {
  TriggerFileStore({Future<Directory> Function()? directory})
    : _directory = directory ?? triggerDirectory;

  final Future<Directory> Function() _directory;

  bool get _skipFiles =>
      identical(_directory, triggerDirectory) && !triggerFilesAvailable;

  @override
  Future<List<TriggerEntry>> read() async {
    if (_skipFiles) return const [];
    try {
      final file = await _file();
      if (!file.existsSync()) return const [];
      final decoded = jsonDecode(await file.readAsString());
      final list =
          (decoded as Map<String, dynamic>)['triggers'] as List<dynamic>;
      return [
        for (final item in list)
          TriggerEntry.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String?> write(List<TriggerEntry> entries) async {
    if (_skipFiles) return null;
    try {
      final file = await _file();
      await file.writeAsString(
        jsonEncode({
          'triggers': [for (final entry in entries) entry.toJson()],
        }),
      );
      return null;
    } catch (_) {
      return 'The trigger could not be saved.';
    }
  }

  Future<File> _file() async {
    final dir = await _directory();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}triggers.json');
  }
}

Future<Directory> triggerDirectory() async {
  final root = await getApplicationDocumentsDirectory();
  return Directory('${root.path}${Platform.pathSeparator}trigger_tool');
}
