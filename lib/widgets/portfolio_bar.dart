import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/calendar_controller.dart';

enum PortfolioLeave { save, discard, cancel }

/// Asks before a dirty portfolio is left behind.
///
/// Returns true when the screen may continue. Save writes the open portfolio.
/// Don't save reloads the last saved buys.
Future<bool> settlePortfolioEdits(
  BuildContext context,
  CalendarController calendar,
) async {
  if (!calendar.usesPortfolios || !calendar.portfolioDirty) return true;
  final choice = await showDialog<PortfolioLeave>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Save changes'),
      content: Text(
        'Save changes to ${calendar.selectedPortfolioName} before continuing?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, PortfolioLeave.discard),
          child: const Text("Don't save"),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, PortfolioLeave.cancel),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, PortfolioLeave.save),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  switch (choice) {
    case PortfolioLeave.save:
      final error = await calendar.savePortfolioChanges();
      if (!context.mounted) return false;
      if (error != null) {
        await showPortfolioNotice(context, 'Save', error);
        return false;
      }
      return true;
    case PortfolioLeave.discard:
      calendar.discardPortfolioChanges();
      return true;
    case PortfolioLeave.cancel:
    case null:
      return false;
  }
}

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

/// Portfolio Choice, and Save for the buys changed since the last load.
class PortfolioBar extends StatelessWidget {
  const PortfolioBar({super.key});

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<CalendarController>();
    if (!calendar.usesPortfolios) return const SizedBox.shrink();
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
                          onChanged: (id) async {
                            if (id == null ||
                                id == calendar.selectedPortfolioId) {
                              return;
                            }
                            final ready = await settlePortfolioEdits(
                              context,
                              calendar,
                            );
                            if (!ready || !context.mounted) return;
                            await calendar.selectPortfolio(id);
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
                  minimumSize: const Size(64, 34),
                  maximumSize: const Size(96, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: calendar.portfolioDirty
                    ? () async {
                        final error = await calendar.savePortfolioChanges();
                        if (!context.mounted || error == null) return;
                        await showPortfolioNotice(context, 'Save', error);
                      }
                    : null,
                child: const Text('Save'),
              ),
            ],
          ),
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
