import 'package:flutter/material.dart';

import 'trigger_date_picker.dart';
import 'trigger_entry.dart';
import 'trigger_list_controller.dart';
import 'trigger_scrip.dart';

const addTriggerTitle = 'Add New Trigger';
const editTriggerTitle = 'Edit Trigger';
const addTriggerIntro = 'Insert a new trigger to check';
const editTriggerIntro = 'Update an existing trigger';
const frequencyLabel = 'Frequency For Check Price';
const frequencyNote =
    'Checks the price at 9:30am, 11:30am, 1:30pm, and 3:15pm India time, Monday to Friday.';

const _blankDate = 'DD/MM/YYYY';

/// First failing field, or null when Add or Save can keep the trigger.
String? validateTriggerForm({
  required String symbol,
  required String name,
  required String stopLoss,
  required String targetPrice,
  required String triggerPrice,
  required DateTime? triggerDate,
}) {
  if (symbol.trim().isEmpty) return 'Enter the stock symbol.';
  if (name.trim().isEmpty) return 'Enter the company name.';
  if (parseTriggerPrice(stopLoss) == null) {
    return 'Enter a stop loss greater than zero.';
  }
  if (parseTriggerPrice(targetPrice) == null) {
    return 'Enter a target price greater than zero.';
  }
  if (parseTriggerPrice(triggerPrice) == null) {
    return 'Enter a trigger price greater than zero.';
  }
  if (triggerDate == null) return 'Choose a trigger date.';
  return null;
}

class TriggerFormScreen extends StatefulWidget {
  const TriggerFormScreen({
    super.key,
    required this.list,
    this.existing,
    this.initialScrip,
    this.now,
  });

  final TriggerListController list;
  final TriggerEntry? existing;

  /// Trigger Scrip to start from when the list is filtered to one label.
  final String? initialScrip;

  /// Clock for the trigger-date calendar. Tests pin this.
  final DateTime Function()? now;

  bool get editing => existing != null;

  @override
  State<TriggerFormScreen> createState() => _TriggerFormScreenState();
}

class _TriggerFormScreenState extends State<TriggerFormScreen> {
  late final TextEditingController _scrip;
  late final TextEditingController _symbol;
  late final TextEditingController _name;
  late final TextEditingController _stopLoss;
  late final TextEditingController _target;
  late final TextEditingController _triggerPrice;
  DateTime? _date;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _scrip = TextEditingController(
      text: existing?.scrip ?? widget.initialScrip ?? '',
    );
    _symbol = TextEditingController(text: existing?.symbol ?? '');
    _name = TextEditingController(text: existing?.name ?? '');
    _stopLoss = TextEditingController(
      text: existing == null ? '' : triggerPriceField(existing.stopLoss),
    );
    _target = TextEditingController(
      text: existing == null ? '' : triggerPriceField(existing.targetPrice),
    );
    _triggerPrice = TextEditingController(
      text: existing == null ? '' : triggerPriceField(existing.triggerPrice),
    );
    _date = existing?.triggerDate;
  }

  @override
  void dispose() {
    _scrip.dispose();
    _symbol.dispose();
    _name.dispose();
    _stopLoss.dispose();
    _target.dispose();
    _triggerPrice.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnlyNow();
    final picked = await showTriggerDatePicker(context, today: today);
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
  }

  DateTime dateOnlyNow() {
    final clock = widget.now ?? DateTime.now;
    final now = clock();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _submit() async {
    final scripError = validateTriggerScrip(
      _scrip.text,
      requiredField: !widget.editing,
    );
    if (scripError != null) {
      setState(() => _error = scripError);
      return;
    }
    final error = validateTriggerForm(
      symbol: _symbol.text,
      name: _name.text,
      stopLoss: _stopLoss.text,
      targetPrice: _target.text,
      triggerPrice: _triggerPrice.text,
      triggerDate: _date,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final existing = widget.existing;
    final scripText = _scrip.text.trim();
    final entry = TriggerEntry(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      symbol: _symbol.text.trim(),
      name: _name.text.trim(),
      scrip: scripText.isEmpty
          ? ''
          : canonicalTriggerScrip(
              triggerScripChoices(widget.list.entries),
              scripText,
            ),
      stopLoss: parseTriggerPrice(_stopLoss.text)!,
      targetPrice: parseTriggerPrice(_target.text)!,
      triggerPrice: parseTriggerPrice(_triggerPrice.text)!,
      triggerDate: _date!,
      checkFrequency: marketCheckFrequency,
    );
    final saved = existing == null
        ? await widget.list.add(entry)
        : await widget.list.update(entry);
    if (!mounted) return;
    if (saved != null) {
      setState(() {
        _saving = false;
        _error = saved;
      });
      return;
    }
    Navigator.pop(context);
  }

  void _showFrequencyNote() {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 4, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  frequencyNote,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(height: 1.45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final editing = widget.editing;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? editTriggerTitle : addTriggerTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Text(
                      editing ? editTriggerIntro : addTriggerIntro,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _TriggerScripField(
                      controller: _scrip,
                      choices: triggerScripChoices(widget.list.entries),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _symbol,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Stock Symbol',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Company Name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _priceField(_stopLoss, 'Stop Loss'),
                    const SizedBox(height: 12),
                    _priceField(_target, 'Target Price'),
                    const SizedBox(height: 12),
                    _priceField(_triggerPrice, 'Trigger Price'),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Text(
                              'Trigger Date',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const Spacer(),
                            Text(
                              _date == null
                                  ? _blankDate
                                  : formatTriggerDate(_date!),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: _date == null
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            frequencyLabel,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Frequency details',
                          visualDensity: VisualDensity.compact,
                          onPressed: _showFrequencyNote,
                          icon: const Icon(Icons.info_outline),
                        ),
                      ],
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: marketCheckFrequency,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                          value: marketCheckFrequency,
                          child: Text(marketCheckFrequency),
                        ),
                      ],
                      onChanged: null,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Center(
                child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 36,
                      vertical: 14,
                    ),
                  ),
                  child: Text(editing ? 'Save' : 'Add'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priceField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
  }
}

/// Types a new Trigger Scrip or picks one that is already saved.
class _TriggerScripField extends StatefulWidget {
  const _TriggerScripField({required this.controller, required this.choices});

  final TextEditingController controller;
  final List<String> choices;

  @override
  State<_TriggerScripField> createState() => _TriggerScripFieldState();
}

class _TriggerScripFieldState extends State<_TriggerScripField> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  void _choose(String name) {
    widget.controller.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = filterTriggerScrips(
      widget.choices,
      widget.controller.text,
    );
    if (!_open) {
      final text = widget.controller.text;
      return InkWell(
        key: const Key('trigger-scrip-field'),
        onTap: () => setState(() => _open = true),
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Trigger Scrip',
            suffixIcon: Icon(Icons.arrow_drop_down),
          ),
          child: SizedBox(
            height: 24,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: text.isEmpty
                      ? scheme.onSurfaceVariant
                      : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('trigger-scrip-field'),
          controller: widget.controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Trigger Scrip',
            suffixIcon: Icon(Icons.search),
          ),
          onSubmitted: (_) => setState(() => _open = false),
        ),
        if (filtered.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final name = filtered[index];
                return InkWell(
                  onTap: () => _choose(name),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
