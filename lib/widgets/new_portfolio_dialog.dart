import 'package:flutter/material.dart';

import '../models/saved_portfolio.dart';

enum NewPortfolioAction { blank, import }

/// The name typed in New Portfolio, and which action was chosen.
class NewPortfolioRequest {
  const NewPortfolioRequest({required this.name, required this.action});

  final String name;
  final NewPortfolioAction action;
}

/// Asks for a portfolio name, then a blank calendar or an import.
///
/// Returns null when the dialog is dismissed.
Future<NewPortfolioRequest?> showNewPortfolioDialog(BuildContext context) {
  return showDialog<NewPortfolioRequest>(
    context: context,
    builder: (context) => const _NewPortfolioDialog(),
  );
}

class _NewPortfolioDialog extends StatefulWidget {
  const _NewPortfolioDialog();

  @override
  State<_NewPortfolioDialog> createState() => _NewPortfolioDialogState();
}

class _NewPortfolioDialogState extends State<_NewPortfolioDialog> {
  late final TextEditingController _name;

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

  bool get _canContinue => portfolioMatchKey(_name.text).isNotEmpty;

  void _choose(NewPortfolioAction action) {
    if (!_canContinue) return;
    Navigator.pop(
      context,
      NewPortfolioRequest(name: _name.text.trim(), action: action),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'New Portfolio',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Portfolio name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _canContinue
                  ? () => _choose(NewPortfolioAction.blank)
                  : null,
              child: const Text(
                'Create a blank portfolio',
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _canContinue
                  ? () => _choose(NewPortfolioAction.import)
                  : null,
              child: const Text(
                'Import a portfolio',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
