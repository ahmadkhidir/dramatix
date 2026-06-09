/// SceneCard — collapsible card showing scene index, thumbnail, setting,
/// character count, and estimated duration.
///
/// Supports drag handle, tap-to-edit, swipe-to-delete, and action menu
/// for split/merge operations.
///
/// Used on: Scene Planner, Story Detail.
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/scene.dart';
import 'package:dramatix/core/theme/app_colors.dart';

/// A card representing a single scene in the story sequence.
///
/// Shows scene number, title, setting summary, character count badge,
/// and duration estimate. Supports drag handle for reorder, tap to edit,
/// delete, split, and merge-with-next actions.
class SceneCard extends StatelessWidget {
  final Scene scene;
  final int sceneNumber;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool showDragHandle;
  final bool showDeleteButton;
  final bool showCharacterWarning;
  final bool highlighted;
  final VoidCallback? onSplit;
  final VoidCallback? onMergeWithNext;
  final VoidCallback? onPromptWizard;

  const SceneCard({
    super.key,
    required this.scene,
    required this.sceneNumber,
    this.onTap,
    this.onDelete,
    this.showDragHandle = true,
    this.showDeleteButton = true,
    this.showCharacterWarning = false,
    this.highlighted = false,
    this.onSplit,
    this.onMergeWithNext,
    this.onPromptWizard,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final characters = scene.charactersPresent;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: highlighted ? 2 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: highlighted
            ? const BorderSide(color: AppColors.dramaticCrimson, width: 2)
            : showCharacterWarning
                ? const BorderSide(color: AppColors.warningAmber, width: 2)
                : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Drag handle
              if (showDragHandle)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(
                    Icons.drag_handle,
                    color: AppColors.sceneGray,
                    size: 20,
                  ),
                ),

              // Scene number badge
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: highlighted
                      ? AppColors.dramaticCrimson.withValues(alpha: 0.2)
                      : AppColors.dramaticCrimson.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$sceneNumber',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppColors.dramaticCrimson,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      scene.title ?? 'Scene $sceneNumber',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),

                    // Setting summary
                    if (scene.settingSummary.isNotEmpty)
                      Text(
                        scene.settingSummary,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.sceneGray,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                    const SizedBox(height: 6),

                    // Badges row
                    Row(
                      children: [
                        // Character count badge
                        Expanded(
                          child: _Badge(
                            icon: Icons.people_outline,
                            label: characters.isEmpty
                                ? 'Establishing shot'
                                : '${characters.length} character${characters.length == 1 ? '' : 's'}',
                            highlight: showCharacterWarning,
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Mood badge (if set)
                        if (scene.mood != null && scene.mood!.isNotEmpty)
                          Expanded(
                            child: _Badge(
                              icon: Icons.mood,
                              label: scene.mood!,
                            ),
                          ),
                        const SizedBox(width: 8),

                        // Duration estimate
                        if (scene.estimatedDurationSec != null)
                          Expanded(
                            child: _Badge(
                              icon: Icons.timer_outlined,
                              label: '${scene.estimatedDurationSec}s',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // Action menu (split / merge / delete)
              if (showDeleteButton)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 18),
                  color: AppColors.sceneGray,
                  tooltip: 'Scene actions',
                  padding: EdgeInsets.zero,
                  onSelected: (value) {
                    switch (value) {
                      case 'prompt_wizard':
                        onPromptWizard?.call();
                      case 'delete':
                        onDelete?.call();
                      case 'split':
                        onSplit?.call();
                      case 'merge':
                        onMergeWithNext?.call();
                    }
                  },
                  itemBuilder: (context) => [
                    if (onPromptWizard != null)
                      const PopupMenuItem<String>(
                        value: 'prompt_wizard',
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 18,
                              color: AppColors.stageGold,
                            ),
                            SizedBox(width: 8),
                            Text('Prompt Wizard'),
                          ],
                        ),
                      ),
                    if (onSplit != null)
                      const PopupMenuItem<String>(
                        value: 'split',
                        child: Row(
                          children: [
                            Icon(
                              Icons.call_split,
                              size: 18,
                              color: AppColors.sceneGray,
                            ),
                            SizedBox(width: 8),
                            Text('Split Scene'),
                          ],
                        ),
                      ),
                    if (onMergeWithNext != null)
                      const PopupMenuItem<String>(
                        value: 'merge',
                        child: Row(
                          children: [
                            Icon(
                              Icons.merge,
                              size: 18,
                              color: AppColors.sceneGray,
                            ),
                            SizedBox(width: 8),
                            Text('Merge with Next'),
                          ],
                        ),
                      ),
                    if (onDelete != null)
                      const PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.errorRed,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Delete Scene',
                              style: TextStyle(color: AppColors.errorRed),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small badge with icon + label used in the SceneCard.
class _Badge extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const _Badge({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = highlight ? AppColors.warningAmber : AppColors.sceneGray;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: highlight ? FontWeight.w600 : FontWeight.normal,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
