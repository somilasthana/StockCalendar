import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/dates.dart';
import 'trigger_entry.dart';
import 'trigger_list_controller.dart';
import 'trigger_scrip.dart';

/// Trigger files use their own Drive channel so this flow can change without
/// touching the personal calendar or Expert Scrip pickers.
const _channel = MethodChannel('stockcalendar/trigger');

/// Shown when the trigger list has nothing that can be written out.
const noTriggersToExport = 'There are no triggers to export.';

/// File name offered in the Google Drive save screen.
String triggerExportFileName(DateTime day) =>
    'triggers-${formatIsoDate(day)}.json';

/// Sentence for the dialog after the file is saved.
String describeTriggerExport(int count) {
  final noun = count == 1 ? 'trigger' : 'triggers';
  return 'Exported $count $noun.';
}

/// Sentence for the dialog after a file replaces the trigger list.
String describeTriggerImport(int count) {
  final noun = count == 1 ? 'trigger' : 'triggers';
  return 'Imported $count $noun.';
}

/// JSON text in the same shape as the trigger file on the phone.
class TriggerExportDocument {
  const TriggerExportDocument({required this.json, required this.count});

  final String json;
  final int count;
}

/// One file of triggers, or why that file cannot replace the list.
class TriggerFileRead {
  const TriggerFileRead._({this.error, this.entries = const []});

  const TriggerFileRead.ok(List<TriggerEntry> entries)
    : this._(entries: entries);

  const TriggerFileRead.fail(String message) : this._(error: message);

  final String? error;
  final List<TriggerEntry> entries;
}

/// Writes [entries] when the list has at least one trigger.
TriggerExportDocument? writeTriggerFile(List<TriggerEntry> entries) {
  if (entries.isEmpty) return null;
  return TriggerExportDocument(
    json: const JsonEncoder.withIndent('    ').convert({
      'triggers': [for (final entry in entries) entry.toJson()],
    }),
    count: entries.length,
  );
}

/// Reads a trigger export. A file that is not that shape leaves the list as it is.
TriggerFileRead readTriggerFile(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } catch (_) {
    return const TriggerFileRead.fail('This file could not be read.');
  }
  if (decoded is! Map) {
    return const TriggerFileRead.fail('This file is not a list of triggers.');
  }
  final rawList = Map<String, dynamic>.from(decoded)['triggers'];
  if (rawList is! List) {
    return const TriggerFileRead.fail('This file is not a list of triggers.');
  }
  if (rawList.isEmpty) {
    return const TriggerFileRead.fail('This file has no triggers.');
  }

  final seen = <String>{};
  final spellings = <String, String>{};
  final entries = <TriggerEntry>[];
  for (var index = 0; index < rawList.length; index++) {
    final row = index + 1;
    final raw = rawList[index];
    if (raw is! Map) {
      return TriggerFileRead.fail('Trigger $row could not be read.');
    }
    final parsed = _readEntry(
      Map<String, dynamic>.from(raw),
      row,
      seen,
      spellings,
    );
    final error = parsed.error;
    if (error != null) return TriggerFileRead.fail(error);
    entries.add(parsed.entry!);
  }
  return TriggerFileRead.ok(entries);
}

/// Replaces the triggers on this phone with a file from Google Drive.
Future<void> importTriggers(BuildContext context) async {
  final list = context.read<TriggerListController>();
  final picked = await _openTriggerFile();
  if (!context.mounted || picked.cancelled) return;
  final openError = picked.error;
  if (openError != null) {
    await _notice(context, 'Import', openError);
    return;
  }
  final file = readTriggerFile(picked.text!);
  final fileError = file.error;
  if (fileError != null) {
    if (!context.mounted) return;
    await _notice(context, 'Import', fileError);
    return;
  }
  final saveError = await list.replace(file.entries);
  if (!context.mounted) return;
  if (saveError != null) {
    await _notice(context, 'Import', saveError);
    return;
  }
  await _notice(context, 'Import', describeTriggerImport(file.entries.length));
}

/// Writes the trigger list to a file, starting in Google Drive on Android.
Future<void> exportTriggers(BuildContext context) async {
  final list = context.read<TriggerListController>();
  await list.load();
  if (!context.mounted) return;
  final document = writeTriggerFile(list.entries);
  if (document == null) {
    await _notice(context, 'Export', noTriggersToExport);
    return;
  }

  final Uri? saved;
  try {
    saved = await _saveTriggerFile(
      fileName: triggerExportFileName(DateTime.now()),
      bytes: utf8.encode(document.json),
    );
  } catch (_) {
    if (!context.mounted) return;
    await _notice(context, 'Export', 'This file could not be saved.');
    return;
  }
  if (!context.mounted || saved == null) return;
  await _notice(context, 'Export', describeTriggerExport(document.count));
}

class _ParsedEntry {
  const _ParsedEntry.ok(this.entry) : error = null;
  const _ParsedEntry.fail(this.error) : entry = null;

  final TriggerEntry? entry;
  final String? error;
}

_ParsedEntry _readEntry(
  Map<String, dynamic> raw,
  int row,
  Set<String> seen,
  Map<String, String> spellings,
) {
  final symbol = raw['symbol'];
  if (symbol is! String || symbol.trim().isEmpty) {
    return _ParsedEntry.fail('Trigger $row needs a stock symbol.');
  }
  final name = raw['name'];
  if (name is! String || name.trim().isEmpty) {
    return _ParsedEntry.fail('Trigger $row needs a company name.');
  }
  final stopLoss = _price(raw['stopLoss']);
  final targetPrice = _price(raw['targetPrice']);
  final triggerPrice = _price(raw['triggerPrice']);
  if (stopLoss == null || targetPrice == null || triggerPrice == null) {
    return _ParsedEntry.fail(
      'Trigger $row needs a stop loss, target price, and trigger price greater than zero.',
    );
  }
  final triggerDate = _date(raw['triggerDate']);
  if (triggerDate == null) {
    return _ParsedEntry.fail(
      'Trigger $row needs a trigger date as year-month-day.',
    );
  }

  var id = raw['id'] is String ? (raw['id'] as String).trim() : '';
  if (id.isEmpty || !seen.add(id)) id = _freshId(seen, row);
  final frequency = raw['checkFrequency'];
  return _ParsedEntry.ok(
    TriggerEntry(
      id: id,
      symbol: symbol.trim(),
      name: name.trim(),
      scrip: storedTriggerScrip(raw['scrip'], spellings),
      stopLoss: stopLoss,
      targetPrice: targetPrice,
      triggerPrice: triggerPrice,
      triggerDate: triggerDate,
      checkFrequency: frequency is String && frequency.trim().isNotEmpty
          ? frequency.trim()
          : marketCheckFrequency,
      done: raw['done'] == true,
    ),
  );
}

num? _price(Object? value) {
  if (value is! num || value <= 0) return null;
  return value;
}

DateTime? _date(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12) return null;
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

String _freshId(Set<String> seen, int row) {
  var id = 'trigger_$row';
  var n = row;
  while (!seen.add(id)) {
    n += 1;
    id = 'trigger_$n';
  }
  return id;
}

class _DriveText {
  const _DriveText._({this.text, this.error, required this.cancelled});

  const _DriveText.cancelled() : this._(cancelled: true);

  const _DriveText.opened(String text) : this._(text: text, cancelled: false);

  const _DriveText.failed(String message)
    : this._(error: message, cancelled: false);

  final String? text;
  final String? error;
  final bool cancelled;
}

/// Android opens Google Drive. Other platforms use the system file picker.
Future<_DriveText> _openTriggerFile() async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      final selected = await _channel.invokeMethod<String>('openDrive');
      if (selected == null) return const _DriveText.cancelled();
      return _DriveText.opened(selected);
    } on PlatformException catch (error) {
      return _DriveText.failed(_openMessage(error.code));
    } on MissingPluginException {
      return const _DriveText.failed('Google Drive could not be opened.');
    }
  }
  try {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Import triggers',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return const _DriveText.cancelled();
    return _DriveText.opened(utf8.decode(await picked.readAsBytes()));
  } on MissingPluginException {
    return const _DriveText.failed('Google Drive could not be opened.');
  } catch (_) {
    return const _DriveText.failed('This file could not be read.');
  }
}

String _openMessage(String code) {
  return switch (code) {
    'not_drive' => 'Choose a file in Google Drive.',
    'unreadable' => 'The file could not be read.',
    'busy' => 'A file picker is already open.',
    _ => 'Google Drive could not be opened.',
  };
}

Future<Uri?> _saveTriggerFile({
  required String fileName,
  required Uint8List bytes,
}) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    final saved = await _channel.invokeMethod<String>('saveJson', {
      'fileName': fileName,
      'bytes': bytes,
    });
    if (saved == null || saved.isEmpty) return null;
    return Uri.tryParse(saved);
  }
  return FilePicker.saveFile(
    dialogTitle: 'Export triggers',
    fileName: fileName,
    mimeType: 'application/json',
    bytes: bytes,
  );
}

Future<void> _notice(BuildContext context, String title, String message) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
