import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expert_run.dart';
import '../state/calendar_controller.dart';

Future<void> showPortfolioNotice(
  BuildContext context,
  String title,
  String message,
) {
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

Future<void> _confirmDeletePortfolio(
  BuildContext context,
  CalendarController calendar,
) async {
  final name = calendar.selectedPortfolioName;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete portfolio'),
      content: Text('This will remove $name and every buy on its calendar.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('No'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Yes'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final error = await calendar.deleteSelectedPortfolio();
  if (!context.mounted || error == null) return;
  await showPortfolioNotice(context, 'Delete portfolio', error);
}

/// Portfolio Choice, and Delete for the portfolio on screen.
class PortfolioBar extends StatelessWidget {
  const PortfolioBar({super.key});

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<CalendarController>();
    if (!calendar.usesPortfolios) return const SizedBox.shrink();
    final caption = allocationStrategyCaption(
      calendar.selectedAllocationStrategy,
    );
    final dark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = dark ? const Color(0xFF7EE0D6) : const Color(0xFF149A94);
    final line = dark ? const Color(0xFF3C4043) : const Color(0xFFE4E7EB);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PortfolioChoiceTitle(),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: line),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SizedBox(
                    height: 34,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: calendar.selectedPortfolioId,
                          isExpanded: true,
                          isDense: true,
                          iconSize: 18,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          items: [
                            for (final portfolio in calendar.portfolios)
                              DropdownMenuItem(
                                value: portfolio.id,
                                child: _PortfolioName(
                                  name: portfolio.name,
                                  iconColor: iconColor,
                                ),
                              ),
                          ],
                          onChanged: (id) {
                            if (id == null ||
                                id == calendar.selectedPortfolioId) {
                              return;
                            }
                            calendar.selectPortfolio(id);
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(72, 34),
                  maximumSize: const Size(110, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(color: line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: calendar.canDeletePortfolio
                    ? () => _confirmDeletePortfolio(context, calendar)
                    : null,
                child: const Text('Delete'),
              ),
            ],
          ),
          if (caption != null) ...[
            const SizedBox(height: 6),
            Text(
              caption,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11,
                height: 1.2,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Landing-page ink fading into the landing teal.
class _PortfolioChoiceTitle extends StatelessWidget {
  const _PortfolioChoiceTitle();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = dark
        ? const [Color(0xFFE8EAED), Color(0xFF7EE0D6)]
        : const [Color(0xFF1B2330), Color(0xFF2BBFB8)];
    return ShaderMask(
      shaderCallback: (bounds) {
        return LinearGradient(colors: colors)
            .createShader(Rect.fromLTWH(0, 0, bounds.width, bounds.height));
      },
      child: const Text(
        'Portfolio Choice',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          height: 1.1,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
    );
  }
}

class _PortfolioName extends StatelessWidget {
  const _PortfolioName({required this.name, required this.iconColor});

  final String name;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.savings_outlined, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
