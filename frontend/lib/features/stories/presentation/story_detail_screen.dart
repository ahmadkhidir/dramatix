/// Story Detail — view and manage a single story.
///
/// Shows:
/// - Header: title, status badge, last-modified
/// - Action bar: Edit, Duplicate, Delete
/// - Metadata: genre, model, aspect ratio, language
/// - Cast section placeholder (horizontal CharacterCards — Slice 1.4)
/// - Scene breakdown placeholder (SceneCards — Slice 1.5)
/// - Credit breakdown placeholder
///
/// See docs/Dramatix/screens.md#15-story-detail.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/di/services_provider.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/core/widgets/model_chip.dart';
import 'package:dramatix/core/widgets/status_badge.dart';

class StoryDetailScreen extends StatefulWidget {
  final String storyId;

  const StoryDetailScreen({super.key, required this.storyId});

  @override
  State<StoryDetailScreen> createState() => _StoryDetailScreenState();
}

class _StoryDetailScreenState extends State<StoryDetailScreen> {
  Story? _story;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchStory();
  }

  Future<void> _fetchStory() async {
    setState(() {
      _loading = _story == null;
      _error = null;
    });

    try {
      final services = context.read<ServicesProvider>();
      final story = await services.storyService.getStory(widget.storyId);
      if (mounted) {
        if (story == null) {
          setState(() {
            _loading = false;
            _error = 'Story not found. It may have been deleted.';
          });
        } else {
          setState(() {
            _story = story;
            _loading = false;
          });
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load story.';
        });
      }
    }
  }

  Future<void> _deleteStory() async {
    if (_story == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Story'),
        content: Text('Delete "${_story!.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final services = context.read<ServicesProvider>();
        await services.storyService.deleteStory(widget.storyId);
        if (mounted) context.go('/dashboard');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to delete story')),
          );
        }
      }
    }
  }

  Future<void> _duplicateStory() async {
    if (_story == null) return;
    try {
      final services = context.read<ServicesProvider>();
      await services.storyService.duplicateStory(widget.storyId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${_story!.title}" duplicated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to duplicate story')),
        );
      }
    }
  }

  String _formatDate(DateTime dt) {
    return DateFormat('MMM d, yyyy · h:mm a').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_story?.title ?? 'Story Detail'),
        actions: [
          if (_story != null) ...[
            IconButton(
              icon: const Icon(Icons.copy),
              onPressed: _duplicateStory,
              tooltip: 'Duplicate',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _deleteStory,
              tooltip: 'Delete',
            ),
          ],
        ],
      ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: AppColors.errorRed)),
            const SizedBox(height: 12),
            TextButton(onPressed: _fetchStory, child: const Text('Retry')),
            TextButton(
              onPressed: () => context.go('/dashboard'),
              child: const Text('Back to Dashboard'),
            ),
          ],
        ),
      );
    }

    final story = _story!;
    final isDraft = story.status == StoryStatus.draft;
    final isReady = story.status == StoryStatus.completed;
    final isFailed = story.status == StoryStatus.failed;

    return RefreshIndicator(
      onRefresh: _fetchStory,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header section
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story.title,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Last modified ${_formatDate(story.updatedAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(status: story.status.name),
            ],
          ),

          const SizedBox(height: 16),

          // Action bar
          Wrap(
            spacing: 8,
            children: [
              if (isDraft) ...[
                ActionChip(
                  avatar: const Icon(Icons.edit, size: 16),
                  label: const Text('Edit Story'),
                  onPressed: () {
                    // Future: reopen wizard. For now, edit title inline.
                    _showEditDialog();
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.movie_creation_outlined,
                      size: 16),
                  label: const Text('Plan Scenes'),
                  onPressed: () {
                    context.pushNamed('scenePlanner',
                        pathParameters: {
                          'storyId': _story!.storyId,
                        });
                  },
                ),
              ],
              if (isReady) ...[
                ActionChip(
                  avatar: const Icon(Icons.play_arrow, size: 16),
                  label: const Text('Play Full Story'),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Video playback coming in Slice 1.12.'),
                      ),
                    );
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.file_download, size: 16),
                  label: const Text('Export'),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Export coming in Slice 1.13.'),
                      ),
                    );
                  },
                ),
              ],
              if (isFailed)
                ActionChip(
                  avatar: const Icon(Icons.warning_amber, size: 16),
                  label: const Text('Review Issues'),
                  onPressed: () {},
                ),
              ActionChip(
                avatar: const Icon(Icons.copy, size: 16),
                label: const Text('Duplicate'),
                onPressed: _duplicateStory,
              ),
              ActionChip(
                avatar: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Delete'),
                onPressed: _deleteStory,
                color: WidgetStateProperty.all(
                  AppColors.errorRed.withValues(alpha: 0.1),
                ),
              ),
            ],
          ),

          const Divider(height: 32),

          // Metadata section
          _SectionHeader(title: 'Story Details'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _MetadataRow(label: 'Genre', value: story.genre ?? '—'),
                  _MetadataRow(
                    label: 'Audience',
                    value: story.audience ?? 'General',
                  ),
                  _MetadataRow(
                    label: 'Dialogue Style',
                    value: story.dialogueStyle ?? '—',
                  ),
                  _MetadataRow(
                    label: 'Model',
                    value: story.modelSelection,
                    trailing: ModelChip(modelName: story.modelSelection),
                  ),
                  _MetadataRow(
                    label: 'Aspect Ratio',
                    value: story.aspectRatio,
                  ),
                  _MetadataRow(
                    label: 'Language',
                    value: story.language.toUpperCase(),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Premise section
          if (story.premise.isNotEmpty) ...[
            _SectionHeader(title: 'Premise'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  story.premise,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Cast section (placeholder)
          _SectionHeader(title: 'Cast', action: 'Edit', onAction: () {}),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.people_outline,
                        size: 32, color: AppColors.sceneGray),
                    const SizedBox(height: 8),
                    Text(
                      isDraft
                          ? 'Add characters to your story'
                          : 'No characters yet',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Character creation available in the full wizard.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Scenes section (placeholder)
          _SectionHeader(title: 'Scenes', action: 'Edit', onAction: () {}),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.movie_filter_outlined,
                        size: 32, color: AppColors.sceneGray),
                    const SizedBox(height: 8),
                    Text(
                      isDraft
                          ? 'Plan your story\'s scenes'
                          : 'No scenes defined',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Scene planning available in the full wizard.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditDialog() {
    if (_story == null) return;
    final titleCtrl = TextEditingController(text: _story!.title);
    final premiseCtrl = TextEditingController(text: _story!.premise);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Story'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: premiseCtrl,
                decoration: const InputDecoration(labelText: 'Premise'),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final services = context.read<ServicesProvider>();
              try {
                await services.storyService.updateStory(
                  _story!.storyId,
                  title: titleCtrl.text.trim(),
                  premise: premiseCtrl.text.trim(),
                );
                Navigator.of(ctx).pop();
                _fetchStory();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to update story')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Private sub-widgets
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const _SectionHeader({required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _MetadataRow extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;

  const _MetadataRow({
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.sceneGray,
                  ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
