/// EmptyState — branded illustration + message + optional CTA for empty lists.
///
/// Used across Dashboard, My Stories, Cast Library, and other screens.
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A reusable empty-state widget with icon, message, and optional CTA button.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? subtitle;
  final String? ctaLabel;
  final VoidCallback? onCta;

  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.subtitle,
    this.ctaLabel,
    this.onCta,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.sceneGray.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.sceneGray),
          const SizedBox(height: 12),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppColors.sceneGray,
                ),
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.sceneGray.withValues(alpha: 0.7),
                  ),
              textAlign: TextAlign.center,
            ),
          ],
          if (ctaLabel != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onCta, child: Text(ctaLabel!)),
          ],
        ],
      ),
    );
  }
}
