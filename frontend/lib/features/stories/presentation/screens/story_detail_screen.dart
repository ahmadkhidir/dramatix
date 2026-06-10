/// Story Detail — view and manage a single story.
///
/// Shows:
/// - Cover image hero (upload, generate, or placeholder)
/// - Header: title, status badge, last-modified
/// - Action bar: Edit, Cast Characters, Plan Scenes, Duplicate, Delete
/// - Metadata: genre, model, aspect ratio, language
/// - Cast section: CharacterCards for story's characters, or add-characters CTA
/// - Scene breakdown placeholder (SceneCards — future slice)
/// - Credit breakdown placeholder
///
/// See docs/Dramatix/screens.md#15-story-detail.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/character_relationship.dart';
import 'package:dramatix/core/domain/entities/scene.dart';
import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/relationships/data/repositories/character_relationship_repository.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/core/widgets/character_card.dart';
import 'package:dramatix/core/widgets/model_chip.dart';
import 'package:dramatix/core/widgets/scene_card.dart';
import 'package:dramatix/core/widgets/status_badge.dart';
import 'package:dramatix/core/widgets/story_card.dart' show buildStoryThumbnail;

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

  // Story's cast
  List<Character> _cast = [];
  bool _castLoading = true;
  String? _castError;

  // Cover image
  bool _generatingCover = false;

  // Story's scenes
  List<Scene> _scenes = [];
  bool _scenesLoading = true;
  String? _scenesError;

  // Story's relationships
  List<CharacterRelationship> _relationships = [];
  bool _relationshipsLoading = true;

  final _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchStory();
    _fetchCast();
    _fetchScenes();
    _fetchRelationships();
  }

  Future<void> _fetchCast() async {
    setState(() => _castError = null);

    try {
      final characters =
          await context.read<CharacterRepository>().listByStory(widget.storyId);
      if (mounted) {
        setState(() {
          _cast = characters;
          _castLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _castLoading = false;
          _castError = 'Could not load characters.';
        });
      }
    }
  }

  /// Fetch scenes for this story from the API.
  Future<void> _fetchScenes() async {
    setState(() => _scenesError = null);

    try {
      final scenes =
          await context.read<SceneRepository>().listScenes(widget.storyId);
      if (mounted) {
        setState(() {
          _scenes = scenes;
          _scenesLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _scenesLoading = false;
          _scenesError = 'Could not load scenes.';
        });
      }
    }
  }

  Future<void> _fetchRelationships() async {
    try {
      final rels = await context
          .read<CharacterRelationshipRepository>()
          .listByStory(widget.storyId);
      if (mounted) {
        setState(() {
          _relationships = rels;
          _relationshipsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _relationshipsLoading = false);
      }
    }
  }

  Future<void> _fetchStory() async {
    setState(() {
      _loading = _story == null;
      _error = null;
    });

    try {
      final story =
          await context.read<StoryRepository>().getStory(widget.storyId);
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
        await context.read<StoryRepository>().deleteStory(widget.storyId);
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
      await context.read<StoryRepository>().duplicateStory(widget.storyId);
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

  // -------------------------------------------------------------------------
  // Cover image actions
  // -------------------------------------------------------------------------

  void _showCoverOptions() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Cover Image',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Upload from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUploadCover(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take a Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUploadCover(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('Generate Cover (0.5 credits)'),
              subtitle: const Text('AI-generated from premise & genre'),
              onTap: () {
                Navigator.pop(ctx);
                _generateCover();
              },
            ),
            if (_story?.coverImageUrl != null)
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: AppColors.errorRed),
                title: const Text(
                  'Remove Cover',
                  style: TextStyle(color: AppColors.errorRed),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeCover();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndUploadCover(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 800,
      );
      if (picked == null || !mounted) return;

      final updated = await context.read<StoryRepository>().uploadCoverImage(
            widget.storyId,
            picked.path,
          );
      setState(() => _story = updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload cover: $e')),
        );
      }
    }
  }

  Future<void> _generateCover() async {
    setState(() => _generatingCover = true);
    try {
      final updated = await context.read<StoryRepository>().generateCoverImage(
            widget.storyId,
          );
      if (mounted) {
        setState(() {
          _story = updated;
          _generatingCover = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _generatingCover = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cover generation failed: $e')),
        );
      }
    }
  }

  Future<void> _removeCover() async {
    try {
      final updated = await context.read<StoryRepository>().updateStory(
            widget.storyId,
            coverImageUrl: '', // Clear the cover URL
          );
      if (mounted) setState(() => _story = updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to remove cover')),
        );
      }
    }
  }

  Widget _buildCoverHero(ThemeData theme) {
    final story = _story;
    final coverUrl = story?.coverImageUrl;

    // Build the image content using the shared thumbnail widget
    // which handles HTTP URLs, data URIs, and genre placeholders.
    final imageContent = buildStoryThumbnail(
      coverImageUrl: coverUrl,
      genre: story?.genre,
      height: 200,
      iconSize: 48,
    );

    // If we have a cover URL, overlay a "Change" hint for draft stories
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          imageContent,
          if (story?.status == StoryStatus.draft)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.backstageBlack.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.edit,
                        size: 14, color: AppColors.scriptWhite),
                    const SizedBox(width: 4),
                    Text(
                      'Change',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.scriptWhite,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    // No cover — just the placeholder
    return imageContent;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_story?.title ?? 'Story Detail'),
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

    /// Show editing actions for all statuses except completed.
    final canEdit = !isReady;

    return RefreshIndicator(
      onRefresh: _fetchStory,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Cover image hero
          GestureDetector(
            onTap: _showCoverOptions,
            child: Container(
              height: 200,
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: _buildCoverHero(theme),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _generatingCover ? null : _showCoverOptions,
                    icon: const Icon(Icons.add_a_photo, size: 18),
                    label: Text(
                      _story?.coverImageUrl != null
                          ? 'Change Cover'
                          : 'Add Cover',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _generatingCover ? null : _generateCover,
                    icon: _generatingCover
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome, size: 18),
                    label:
                        Text(_generatingCover ? 'Generating...' : 'Generate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.stageGold,
                    ),
                  ),
                ),
              ],
            ),
          ),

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
                    _showEditDialog();
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.people, size: 16),
                  label: const Text('Cast Characters'),
                  onPressed: () {
                    context.pushNamed(
                      'characterCreate',
                      pathParameters: {'storyId': widget.storyId},
                    );
                  },
                ),
                // Map Relationships — enabled when 2+ characters
                if (_cast.length >= 2)
                  ActionChip(
                    avatar: const Icon(Icons.alt_route, size: 16),
                    label: const Text('Map Relationships'),
                    onPressed: () {
                      context.pushNamed(
                        'relationshipMapper',
                        pathParameters: {'storyId': widget.storyId},
                      );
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
          const _SectionHeader(title: 'Story Details'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _MetadataRow(label: 'Genre', value: story.genre ?? '—'),
                  _MetadataRow(
                    label: 'Audience',
                    value: story.audience?.name ?? 'General',
                  ),
                  _MetadataRow(
                    label: 'Model',
                    value: story.modelSelection.name,
                    trailing: ModelChip(modelName: story.modelSelection.name),
                  ),
                  _MetadataRow(
                    label: 'Aspect Ratio',
                    value: story.aspectRatio?.value ?? '—',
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
            const _SectionHeader(title: 'Premise'),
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

          // Cast section
          _SectionHeader(
            title: 'Cast',
            action: _cast.isNotEmpty ? 'Edit' : null,
            onAction: _cast.isNotEmpty
                ? () => context.pushNamed(
                      'characterCreate',
                      pathParameters: {'storyId': widget.storyId},
                    )
                : null,
          ),
          const SizedBox(height: 8),
          if (_castLoading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (_castError != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        _castError!,
                        style: const TextStyle(color: AppColors.errorRed),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _fetchCast,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (_cast.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: _cast.map((c) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: CharacterCard(
                        character: c,
                        onTap: () =>
                            context.push('/character/${c.characterId}'),
                      ),
                    );
                  }).toList(),
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.people_outline,
                        size: 32,
                        color: AppColors.sceneGray,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No characters yet',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.sceneGray,
                        ),
                      ),
                      if (canEdit) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => context.pushNamed(
                            'characterCreate',
                            pathParameters: {
                              'storyId': widget.storyId,
                            },
                          ),
                          icon: const Icon(Icons.person_add, size: 18),
                          label: const Text('Cast Characters'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Relationships section
          _SectionHeader(
            title: 'Relationships',
            action: _cast.length >= 2 ? 'Map' : null,
            onAction: _cast.length >= 2
                ? () => context.pushNamed(
                      'relationshipMapper',
                      pathParameters: {'storyId': widget.storyId},
                    )
                : null,
          ),
          const SizedBox(height: 8),
          if (_relationshipsLoading)
            const Padding(
              padding: EdgeInsets.only(left: 16, bottom: 8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_cast.length < 2)
            const Padding(
              padding: EdgeInsets.only(left: 16, bottom: 8),
              child: Text('Add more characters to define relationships.'),
            )
          else if (_relationships.isEmpty)
            const Padding(
              padding: EdgeInsets.only(left: 16, bottom: 8),
              child: Text('No relationships defined yet.'),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: () {
                  final tiles = _relationships.map((rel) {
                    final fromName = _cast
                            .where((c) => c.characterId == rel.fromCharacterId)
                            .firstOrNull
                            ?.name ??
                        rel.fromCharacterId;
                    final toName = _cast
                            .where((c) => c.characterId == rel.toCharacterId)
                            .firstOrNull
                            ?.name ??
                        rel.toCharacterId;
                    return ListTile(
                      title: Text(
                        '$fromName → $toName',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(rel.description),
                    );
                  }).toList();

                  final children = <Widget>[];
                  for (var i = 0; i < tiles.length; i++) {
                    children.add(tiles[i]);
                    if (i < tiles.length - 1) {
                      children.add(
                          const Divider(height: 1, indent: 16, endIndent: 16));
                    }
                  }
                  return children;
                }(),
              ),
            ),
          const SizedBox(height: 16),

          // Scenes section
          _SectionHeader(
            title: 'Scenes',
            action: canEdit ? 'Studio' : null,
            onAction: canEdit
                ? () => context.pushNamed(
                      'sceneStudio',
                      pathParameters: {'storyId': widget.storyId},
                    )
                : null,
          ),
          const SizedBox(height: 8),
          if (_scenesLoading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (_scenesError != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        _scenesError!,
                        style: const TextStyle(color: AppColors.errorRed),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _fetchScenes,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (_scenes.isNotEmpty) ...[
            for (var i = 0; i < _scenes.length; i++)
              SceneCard(
                scene: _scenes[i],
                sceneNumber: i + 1,
                showDragHandle: false,
                showDeleteButton: false,
                onTap: () {
                  context.pushNamed(
                    'sceneStudio',
                    pathParameters: {'storyId': widget.storyId},
                    queryParameters: {'sceneId': _scenes[i].sceneId},
                  );
                },
              ),
          ] else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.movie_filter_outlined,
                        size: 32,
                        color: AppColors.sceneGray,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No scenes defined',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.sceneGray,
                        ),
                      ),
                      if (canEdit) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => context.pushNamed(
                            'sceneStudio',
                            pathParameters: {'storyId': widget.storyId},
                          ),
                          icon: const Icon(
                            Icons.movie_creation_outlined,
                            size: 18,
                          ),
                          label: const Text('Open Scene Studio'),
                        ),
                      ],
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
              try {
                await context.read<StoryRepository>().updateStory(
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
