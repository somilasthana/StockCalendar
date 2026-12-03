import 'package:flutter/material.dart';

import '../models/saved_portfolio.dart';

/// Asks for a portfolio name after a file has been read.
///
/// Returns the saved name, or null when the dialog is dismissed. An existing
/// name asks before it replaces that portfolio's buys.
Future<String?> showImportSaveDialog(
  BuildContext context, {
  required String summary,
  required List<String> names,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _ImportSaveDialog(summary: summary, names: names),
  );
}

class _ImportSaveDialog extends StatefulWidget {
  const _ImportSaveDialog({required this.summary, required this.names});

  final String summary;
  final List<String> names;

  @override
  State<_ImportSaveDialog> createState() => _ImportSaveDialogState();
}

class _ImportSaveDialogState extends State<_ImportSaveDialog> {
  late final TextEditingController _name;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController()..addListener(_onName);
  }

  void _onName() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.removeListener(_onName);
    _name.dispose();
    super.dispose();
  }

  bool get _canSave => portfolioMatchKey(_name.text).isNotEmpty;

  Future<void> _save() async {
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) return;
    final match = matchedPortfolioName(widget.names, trimmed);
    if (match != null) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace buys'),
          content: Text('This will replace the buys saved in $match.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes'),
            ),
          ],
        ),
      );
      if (replace == true && mounted) Navigator.pop(context, match);
      return;
    }
    Navigator.pop(context, trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = filterPortfolioNames(widget.names, _name.text);
    final border = BorderSide(color: scheme.outline);

    return AlertDialog(
      title: const Text('Import and Save'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.summary),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.fromBorderSide(border),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_open)
                      InkWell(
                        onTap: () => setState(() => _open = true),
                        child: SizedBox(
                          height: 48,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _name.text.isEmpty
                                        ? 'Portfolio name'
                                        : _name.text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _name.text.isEmpty
                                          ? scheme.onSurfaceVariant
                                          : scheme.onSurface,
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  message: 'Show portfolios',
                                  child: Icon(
                                    Icons.arrow_drop_down,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      TextField(
                        controller: _name,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          hintText: 'Portfolio name',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                          suffixIcon: Icon(Icons.search),
                        ),
                        onSubmitted: (_) => _save(),
                      ),
                    if (_open) ...[
                      Divider(height: 1, color: scheme.outline),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: filtered.isEmpty
                            ? const SizedBox(height: 72)
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final name = filtered[index];
                                  return InkWell(
                                    onTap: () {
                                      _name.value = TextEditingValue(
                                        text: name,
                                        selection: TextSelection.collapsed(
                                          offset: name.length,
                                        ),
                                      );
                                      setState(() => _open = false);
                                    },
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
