/// StoryCard — compact card showing story thumbnail, title, status, and metadata.
///
/// Used on the Dashboard recent-stories row and the My Stories grid/list.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'model_chip.dart';
import 'status_badge.dart';

/// A card displaying a story's thumbnail, title, status, and key metadata.
class StoryCard extends StatelessWidget {
  final Story story;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const StoryCard({
    super.key,
    required this.story,
    this.onTap,
    this.onLongPress,
  });

  String get _formattedDate {
    final now = DateTime.now();
    final diff = now.difference(story.updatedAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(story.updatedAt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.sceneGray.withValues(alpha: 0.15),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail area
            Container(
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.dramaticCrimson.withValues(alpha: 0.08),
              ),
              child: story.coverImageUrl != null
                  ? Image.network(
                      story.coverImageUrl!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorBuilder: (_, __, ___) =>
                          _buildPlaceholderThumbnail(),
                    )
                  : _buildPlaceholderThumbnail(),
            ),
            // Info section
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          story.title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      StatusBadge(status: story.status.name),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formattedDate,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.sceneGray,
                          ),
                        ),
                      ),
                      ModelChip(modelName: story.modelSelection),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderThumbnail() {
    return Center(
      child: Icon(
        Icons.movie_creation_outlined,
        color: AppColors.dramaticCrimson.withValues(alpha: 0.4),
        size: 32,
      ),
    );
  }
}

/// A compact horizontal story card for the Dashboard recent-stories row.
class StoryCardCompact extends StatelessWidget {
  final Story story;
  final VoidCallback? onTap;

  const StoryCardCompact({super.key, required this.story, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.sceneGray.withValues(alpha: 0.15),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 70,
              decoration: BoxDecoration(
                color: AppColors.dramaticCrimson.withValues(alpha: 0.08),
              ),
              child: Center(
                child: Icon(
                  Icons.movie_creation_outlined,
                  color: AppColors.dramaticCrimson.withValues(alpha: 0.4),
                  size: 28,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.title,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  StatusBadge(status: story.status.name),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
