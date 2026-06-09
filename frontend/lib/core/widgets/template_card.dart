/// TemplateCard — card for quick-start templates.
///
/// Shows a cover emoji, title, genre, and cast count.
/// Used on the Dashboard Quick Start row and Template Gallery.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/dashboard.dart';
import 'package:dramatix/core/theme/app_colors.dart';

/// A card displaying a quick-start template.
class TemplateCardWidget extends StatelessWidget {
  final TemplateCard template;
  final VoidCallback? onTap;

  const TemplateCardWidget({
    super.key,
    required this.template,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.sceneGray.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Emoji placeholder
            Container(
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.dramaticCrimson.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  template.coverEmoji,
                  style: const TextStyle(fontSize: 28),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              template.title,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${template.genre} · ${template.castCount} cast',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.sceneGray,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.star, size: 12, color: AppColors.stageGold),
                const SizedBox(width: 2),
                Text(
                  '${template.estimatedCredits}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.stageGold,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
