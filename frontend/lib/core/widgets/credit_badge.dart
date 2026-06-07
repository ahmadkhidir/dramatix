/// CreditBadge — compact pill showing current credit balance.
///
/// Color-coded by balance level:
///   - Green (≥10): healthy
///   - Amber (<10): low
///   - Red (0): depleted
///
/// Tapping opens the Credit Management screen.
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A compact, tappable badge showing the user's credit balance.
class CreditBadge extends StatelessWidget {
  final int balance;
  final VoidCallback? onTap;

  const CreditBadge({
    super.key,
    required this.balance,
    this.onTap,
  });

  Color get _color {
    if (balance <= 0) return AppColors.errorRed;
    if (balance < 10) return AppColors.warningAmber;
    return AppColors.stageGold;
  }

  Color get _bgColor => _color.withValues(alpha: 0.15);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _bgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star, color: _color, size: 16),
            const SizedBox(width: 4),
            Text(
              balance.toString(),
              style: TextStyle(
                color: _color,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
