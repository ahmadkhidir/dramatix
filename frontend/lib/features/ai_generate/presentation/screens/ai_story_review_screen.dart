/// AI-Generated Story Review screen — review and edit AI-parsed story structure.
///
/// Shows all parsed elements (story metadata, characters, relationships,
/// scenes with dialogue) in structured form. User can edit any element
/// or regenerate. Then proceeds to manual media generation per scene.
///
/// See docs/Dramatix/screens.md#8-ai-generated-story-review.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/core/domain/entities/character_relationship.dart';
import 'package:dramatix/core/theme/app_colors.dart';

class AiStoryReviewScreen extends StatelessWidget {
  final Map<String, dynamic> data;

  const AiStoryReviewScreen({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final story = data['story'] as Map<String, dynamic>? ?? {};
    final storyId = data['story_id'] as String?;
    final title = data['title'] as String? ?? story['title'] as String? ?? '';
    final premise =
        data['premise'] as String? ?? story['premise'] as String? ?? '';
    final genre =
        data['genre'] as String? ?? story['genre'] as String? ?? '';
    final characters = data['characters'] as List<dynamic>? ?? [];
    final relationships = data['relationships'] as List<dynamic>? ?? [];
    final scenes = data['scenes'] as List<dynamic>? ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Story is Ready'),
        actions: [
          TextButton.icon(
            onPressed: () => context.pop(), // Go back to input
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Regenerate All'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Success banner
          Card(
            color: AppColors.stageGold.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.check_circle,
                      color: AppColors.stageGold, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Your story is ready! Review and refine before generating media.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Story summary
          Card(
            child: ExpansionTile(
              title: Text(title.isNotEmpty ? title : 'Untitled Story',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  )),
              subtitle: Text(genre.isNotEmpty ? genre : 'No genre specified'),
              initiallyExpanded: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(premise, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 8),
                      Text('ID: $storyId',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.sceneGray,
                          )),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Characters section
          _SectionHeader(
            title: 'Characters (${characters.length})',
            icon: Icons.people,
            actionLabel: 'Edit',
            onAction: storyId != null
                ? () => context.pushNamed('characterCreate',
                      pathParameters: {'storyId': storyId})
                : null,
          ),
          const SizedBox(height: 8),
          ...characters.map((c) {
            final char = c as Map<String, dynamic>;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      AppColors.dramaticCrimson.withValues(alpha: 0.12),
                  child: Text(
                    (char['name'] as String? ?? '?')[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.dramaticCrimson,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(char['name'] as String? ?? 'Unnamed'),
                subtitle: Text(char['role'] as String? ?? ''),
                trailing: const Icon(Icons.edit, size: 18),
              ),
            );
          }),
          const SizedBox(height: 16),

          // Relationships section
          if (relationships.isNotEmpty) ...[
            _SectionHeader(
              title: 'Relationships (${relationships.length})',
              icon: Icons.alt_route,
              actionLabel: 'Edit',
              onAction: storyId != null
                  ? () => context.pushNamed('relationshipMapper',
                        pathParameters: {'storyId': storyId})
                  : null,
            ),
            const SizedBox(height: 8),
            ...relationships.map((r) {
              final rel = r as Map<String, dynamic>;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.arrow_forward, size: 20),
                  title: Text(
                    '${rel['from_character_name'] ?? rel['from_character_id']} → '
                    '${rel['to_character_name'] ?? rel['to_character_id']}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(rel['description'] as String? ?? ''),
                ),
              );
            }),
            const SizedBox(height: 16),
          ],

          // Scenes section
          _SectionHeader(
            title: 'Scenes (${scenes.length})',
            icon: Icons.movie,
          ),
          const SizedBox(height: 8),
          ...scenes.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final scene = entry.value as Map<String, dynamic>;
            final dialogue = scene['dialogue'] as List<dynamic>? ?? [];
            final charsPresent =
                scene['characters_present'] as List<dynamic>? ?? [];

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                title: Text(
                  scene['title'] as String? ?? 'Scene $idx',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${charsPresent.length} characters, '
                  '${dialogue.length} dialogue lines',
                  style: theme.textTheme.bodySmall,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (scene['setting_description'] != null &&
                            (scene['setting_description'] as String).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              scene['setting_description'] as String,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontStyle: FontStyle.italic,
                                color: AppColors.sceneGray,
                              ),
                            ),
                          ),
                        if (scene['mood'] != null)
                          Chip(
                            label: Text(scene['mood'] as String,
                                style: const TextStyle(fontSize: 12)),
                            visualDensity: VisualDensity.compact,
                          ),
                        const SizedBox(height: 8),
                        // Dialogue preview
                        ...dialogue.take(4).map((line) {
                          final l = line as Map<String, dynamic>;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${l['speaker_name'] ?? '?'}: ',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    l['line_text'] as String? ?? '',
                                    style: theme.textTheme.bodySmall,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (dialogue.length > 4)
                          Text(
                            '... and ${dialogue.length - 4} more lines',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.sceneGray,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 100), // Space for button
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: storyId != null
                  ? () => context.pushReplacementNamed(
                        'storyDetail',
                        pathParameters: {'storyId': storyId},
                      )
                  : null,
              icon: const Icon(Icons.build),
              label: const Text('Start Building'),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section header widget
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.stageGold),
        const SizedBox(width: 8),
        Text(title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                )),
        const Spacer(),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}
