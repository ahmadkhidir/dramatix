/// CharacterCard — compact card showing character avatar, name, and role.
///
/// Used on: Cast Library, Scene Planner, Story Detail, Dashboard.
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/theme/app_colors.dart';

/// A compact card displaying a character's avatar thumbnail, name,
/// and voice/role summary. Tapping navigates to the Character Detail screen.
class CharacterCard extends StatelessWidget {
  final Character character;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showRole;
  final bool showStoryCount;
  final int storyCount;

  const CharacterCard({
    super.key,
    required this.character,
    this.onTap,
    this.onLongPress,
    this.showRole = true,
    this.showStoryCount = false,
    this.storyCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatarUrl = _primaryRefUrl();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.dramaticCrimson.withValues(alpha: 0.12),
                backgroundImage:
                    avatarUrl != null ? NetworkImage(avatarUrl) : null,
                child: avatarUrl == null
                    ? Text(
                        _initials,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.dramaticCrimson,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),

              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      character.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    if (showRole && character.role != null)
                      Text(
                        character.role!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.sceneGray,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (showStoryCount && storyCount > 0)
                      Text(
                        'Used in $storyCount ${storyCount == 1 ? 'story' : 'stories'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.stageGold,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),

              // Badge: cast member indicator
              if (character.isCastMember)
                const Icon(
                  Icons.bookmark,
                  size: 18,
                  color: AppColors.stageGold,
                ),
              const SizedBox(width: 8),

              // Chevron
              const Icon(
                Icons.chevron_right,
                color: AppColors.sceneGray,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Return the first available reference image URL, or null.
  String? _primaryRefUrl() {
    if (character.referenceImages.isNotEmpty) {
      return character.referenceImages.first.imageUrl;
    }
    return null;
  }

  /// Derive initials from the character name (up to 2 characters).
  String get _initials {
    final parts = character.name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || character.name.isEmpty) return '?';
    if (parts.length == 1) {
      return parts[0].substring(0, 1).toUpperCase();
    }
    return (parts[0].substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }
}
