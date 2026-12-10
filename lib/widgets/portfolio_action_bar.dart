import 'package:flutter/material.dart';

/// Dashboard, Retro, and Export for the portfolio open on the calendar.
class PortfolioActionBar extends StatelessWidget {
  const PortfolioActionBar({
    super.key,
    required this.onDashboard,
    required this.onRetro,
    required this.onExport,
  });

  final VoidCallback onDashboard;
  final VoidCallback onRetro;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final teal = dark ? const Color(0xFF7EE0D6) : const Color(0xFF149A94);

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.insights_outlined,
                  label: 'Dashboard',
                  color: teal,
                  onPressed: onDashboard,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  icon: Icons.history,
                  label: 'Retro',
                  color: teal,
                  onPressed: onRetro,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  icon: Icons.download,
                  label: 'Export',
                  color: teal,
                  onPressed: onExport,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(color: color),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
