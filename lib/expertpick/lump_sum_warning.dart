import 'package:flutter/material.dart';

import '../logic/fixed_amount_plan.dart';
import '../logic/lump_sum_plan.dart';

/// Stocks whose close was above the lump sum. [scripTitle] is shown in bold.
Future<void> showLumpSumPriceWarning(
  BuildContext context, {
  required String scripTitle,
  required List<PlanStock> stocks,
}) {
  if (stocks.isEmpty || !context.mounted) return Future<void>.value();
  final names = stocks.map(lumpSumStockName).join(', ');
  final title = scripTitle.trim().isEmpty ? 'this scrip' : scripTitle.trim();
  final plain = Theme.of(context).textTheme.bodyMedium;
  final bold = plain?.copyWith(fontWeight: FontWeight.w700);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text.rich(
        TextSpan(
          style: plain,
          children: [
            TextSpan(text: 'Stock $names recommended in '),
            TextSpan(text: title, style: bold),
            const TextSpan(
              text:
                  ' purchase price is higher than the amount chosen for investment. It should be dropped from the analysis.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
