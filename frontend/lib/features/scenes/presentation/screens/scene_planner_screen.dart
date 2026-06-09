/// Scene Planner screen — Wizard Step 3 of 5.
///
/// Define the story's scene sequence: settings, character presence,
/// and scene-level direction. Scenes can be auto-generated or manually
/// created. Supports drag-and-drop reorder, inline editing, split/merge.
///
/// See docs/Dramatix/screens.md#8-scene-planner-wizard-step-3 for spec.
/// See docs/Dramatix/features.md#f-004-scene-planner for acceptance criteria.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/scene.dart';
import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/core/widgets/character_picker.dart';
import 'package:dramatix/core/widgets/empty_state.dart';
import 'package:dramatix/core/widgets/scene_card.dart';

/// Maximum scenes allowed (free tier).
const _maxScenes = 5;

/// Scene Planner — wizard step 3.
///
/// Accepts a [storyId] and fetches story + character data internally.
class ScenePlannerScreen extends StatefulWidget {
  final String storyId;

  const ScenePlannerScreen({
    super.key,
    required this.storyId,
  });

  @override
  State<ScenePlannerScreen> createState() => _ScenePlannerScreenState();
}

class _ScenePlannerScreenState extends State<ScenePlannerScreen> {
  late StoryRepository _storyService;
  late CharacterRepository _characterService;
  late SceneRepository _sceneService;

  // Story data (loaded on init)
  Story? _story;
  List<Character> _storyCharacters = [];
  bool _storyLoading = true;
  String? _storyError;

  // Scene data
  List<Scene> _scenes = [];
  bool _loading = true;
  String? _error;

  // Auto-plan
  bool _autoPlanning = false;
  String? _autoPlanError;

  // Inline add form
  bool _showAddForm = false;
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _timeController = TextEditingController();
  final _moodController = TextEditingController();
  final _actionsController = TextEditingController();
  final _transitionInController = TextEditingController();
  final _transitionOutController = TextEditingController();
  List<String> _selectedCharIds = [];
  bool _adding = false;

  // Inline edit state
  String? _editingSceneId;

  @override
  void initState() {
    super.initState();
        _storyService = context.read<StoryRepository>();
    _characterService = context.read<CharacterRepository>();
    _sceneService = context.read<SceneRepository>();
    _loadStory();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _timeController.dispose();
    _moodController.dispose();
    _actionsController.dispose();
    _transitionInController.dispose();
    _transitionOutController.dispose();
    super.dispose();
  }

  // -----------------------------------------------------------------------
  // Story loading
  // -----------------------------------------------------------------------

  Future<void> _loadStory() async {
    setState(() => _storyLoading = true);

    try {
      final story = await _storyService.getStory(widget.storyId);
      if (story == null) {
        setState(() {
          _storyError = 'Story not found.';
          _storyLoading = false;
        });
        return;
      }
      final characters =
          await _characterService.listByStory(widget.storyId);

      setState(() {
        _story = story;
        _storyCharacters = characters;
        _storyLoading = false;
      });
      await _loadScenes();
    } catch (e) {
      setState(() {
        _storyError = e.toString();
        _storyLoading = false;
      });
    }
  }

  // -----------------------------------------------------------------------
  // Data loading
  // -----------------------------------------------------------------------

  Future<void> _loadScenes() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final scenes = await _sceneService.listScenes(widget.storyId);
      setState(() {
        _scenes = scenes;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // -----------------------------------------------------------------------
  // Auto-plan
  // -----------------------------------------------------------------------

  Future<void> _autoPlan() async {
    // Confirm if scenes already exist
    if (_scenes.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace existing scenes?'),
          content: const Text(
            'Auto-plan will replace all existing scenes. '
            'This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() {
      _autoPlanning = true;
      _autoPlanError = null;
      _editingSceneId = null;
    });

    try {
      final scenes = await _sceneService.autoPlan(
        storyId: widget.storyId,
        premise: _story!.premise,
        characterIds:
            _storyCharacters.map((c) => c.characterId).toList(),
        genre: _story!.genre,
      );
      setState(() {
        _scenes = scenes;
        _autoPlanning = false;
      });
    } catch (e) {
      setState(() {
        _autoPlanError = e.toString();
        _autoPlanning = false;
      });
    }
  }

  // -----------------------------------------------------------------------
  // Manual scene CRUD
  // -----------------------------------------------------------------------

  void _toggleAddForm() {
    setState(() {
      _showAddForm = !_showAddForm;
      _editingSceneId = null;
      if (!_showAddForm) _clearForm();
    });
  }

  void _clearForm() {
    _titleController.clear();
    _locationController.clear();
    _timeController.clear();
    _moodController.clear();
    _actionsController.clear();
    _transitionInController.clear();
    _transitionOutController.clear();
    _selectedCharIds = [];
    _adding = false;
  }

  /// Pre-populate the inline form for editing an existing scene.
  ///
  /// Character IDs in [Scene.charactersPresent] are validated against the
  /// story's current cast.  If an item is not a recognized UUID (legacy data
  /// from older auto-plan runs that stored display names), fall back to a
  /// case-insensitive name match.  Unresolvable items are silently dropped so
  /// they are never sent to the backend as character IDs.
  void _startEditing(Scene scene) {
    final resolvedIds = <String>[];
    for (final item in scene.charactersPresent) {
      final itemStr = item.toString();
      // Try exact UUID match first
      final byId = _storyCharacters
          .where((c) => c.characterId == itemStr)
          .firstOrNull;
      if (byId != null) {
        resolvedIds.add(itemStr);
        continue;
      }
      // Try case-insensitive name match (for auto-plan name-only data)
      final itemLower = itemStr.toLowerCase().trim();
      final byName = _storyCharacters
          .where((c) => c.name.toLowerCase().trim() == itemLower)
          .firstOrNull;
      if (byName != null) {
        resolvedIds.add(byName.characterId);
      }
      // If neither matches, the item is silently dropped — it will not
      // be sent to the backend as a character ID.
    }

    setState(() {
      _editingSceneId = scene.sceneId;
      _showAddForm = false;
      _titleController.text = scene.title ?? '';
      _locationController.text =
          (scene.setting['location'] as String?) ?? '';
      _timeController.text =
          (scene.setting['time'] as String?) ?? '';
      _moodController.text = scene.mood ?? '';
      _actionsController.text = '';
      _transitionInController.text = scene.transitionIn ?? '';
      _transitionOutController.text = scene.transitionOut ?? '';
      _selectedCharIds = resolvedIds;
    });
  }

  /// Cancel inline editing.
  void _cancelEdit() {
    setState(() {
      _editingSceneId = null;
      _clearForm();
    });
  }

  Future<void> _addScene() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter a scene title.'),),
      );
      return;
    }

    // Build setting from location + time
    final setting = <String, String>{};
    final loc = _locationController.text.trim();
    final time = _timeController.text.trim();
    if (loc.isNotEmpty) setting['location'] = loc;
    if (time.isNotEmpty) setting['time'] = time;

    setState(() => _adding = true);

    try {
      // Validate character IDs are in story cast
      final castIds =
          _storyCharacters.map((c) => c.characterId).toSet();
      final invalidIds =
          _selectedCharIds.where((id) => !castIds.contains(id));
      if (invalidIds.isNotEmpty) {
        throw Exception(
          'Some selected characters are not in the story cast.',
        );
      }

      await _sceneService.createScene(
        storyId: widget.storyId,
        title: title,
        setting: setting.isNotEmpty ? setting : null,
        mood: _moodController.text.trim().isNotEmpty
            ? _moodController.text.trim()
            : null,
        charactersPresent:
            _selectedCharIds.isNotEmpty ? _selectedCharIds : null,
        transitionIn: _transitionInController.text.trim().isNotEmpty
            ? _transitionInController.text.trim()
            : null,
        transitionOut: _transitionOutController.text.trim().isNotEmpty
            ? _transitionOutController.text.trim()
            : null,
        actions: _actionsController.text.trim().isNotEmpty
            ? [_actionsController.text.trim()]
            : null,
      );

      _toggleAddForm();
      await _loadScenes();
    } catch (e) {
      setState(() => _adding = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add scene: $e')),
      );
    }
  }

  Future<void> _saveEdit() async {
    if (_editingSceneId == null) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter a scene title.'),),
      );
      return;
    }

    final setting = <String, String>{};
    final loc = _locationController.text.trim();
    final time = _timeController.text.trim();
    if (loc.isNotEmpty) setting['location'] = loc;
    if (time.isNotEmpty) setting['time'] = time;

    setState(() => _adding = true);

    try {
      await _sceneService.updateScene(
        _editingSceneId!,
        title: title,
        setting: setting.isNotEmpty ? setting : null,
        mood: _moodController.text.trim().isNotEmpty
            ? _moodController.text.trim()
            : null,
        charactersPresent: _selectedCharIds,
        transitionIn: _transitionInController.text.trim().isNotEmpty
            ? _transitionInController.text.trim()
            : null,
        transitionOut: _transitionOutController.text.trim().isNotEmpty
            ? _transitionOutController.text.trim()
            : null,
        actions: _actionsController.text.trim().isNotEmpty
            ? [_actionsController.text.trim()]
            : null,
      );

      _cancelEdit();
      await _loadScenes();
    } catch (e) {
      setState(() => _adding = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update scene: $e')),
      );
    }
  }

  Future<void> _deleteScene(Scene scene) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete scene?'),
        content: Text(
          'Are you sure you want to delete '
          '"${scene.title ?? 'Scene'}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.errorRed,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await _sceneService.deleteScene(scene.sceneId);
      setState(() => _editingSceneId = null);
      await _loadScenes();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete: $e')),
      );
    }
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    var effectiveNewIndex = newIndex;
    if (oldIndex < effectiveNewIndex) {
      effectiveNewIndex -= 1;
    }

    final reordered = List<Scene>.from(_scenes);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(effectiveNewIndex, item);

    setState(() => _scenes = reordered);

    try {
      await _sceneService.reorderScenes(
        widget.storyId,
        reordered.map((s) => s.sceneId).toList(),
      );
    } catch (e) {
      await _loadScenes();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to reorder: $e')),
      );
    }
  }

  // -----------------------------------------------------------------------
  // Split / Merge
  // -----------------------------------------------------------------------

  Future<void> _splitScene(Scene scene) async {
    if (_scenes.length >= _maxScenes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cannot split: already at the $_maxScenes scene limit.',
          ),
        ),
      );
      return;
    }

    final newTitleController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Split Scene'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Split "${scene.title ?? 'Scene'}" into two scenes? '
              'Dialogue lines will be divided at the midpoint.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: newTitleController,
              decoration: const InputDecoration(
                labelText: 'New scene title (optional)',
                hintText: 'e.g., Part 2',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Split'),
          ),
        ],
      ),
    );

    newTitleController.dispose();
    if (confirmed != true) return;

    try {
      await _sceneService.splitScene(
        scene.sceneId,
        newTitle: newTitleController.text.trim().isNotEmpty
            ? newTitleController.text.trim()
            : null,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scene split successfully.')),
      );
      await _loadScenes();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to split: $e')),
      );
    }
  }

  Future<void> _mergeWithNext(Scene scene) async {
    // Find the next scene by index
    final nextIndex = _scenes.indexWhere(
        (s) => s.index == scene.index + 1 && s.storyId == scene.storyId,);
    if (nextIndex == -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No scene follows this one to merge with.'),),
      );
      return;
    }

    final nextScene = _scenes[nextIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Merge Scenes'),
        content: Text(
          'Merge "${scene.title ?? 'Scene'}" with '
          '"${nextScene.title ?? 'Next scene'}"? '
          'Dialogue scripts will be combined.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Merge'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _sceneService.mergeScenes(
        [scene.sceneId, nextScene.sceneId],
        mergedTitle: scene.title,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scenes merged successfully.')),
      );
      await _loadScenes();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to merge: $e')),
      );
    }
  }

  // -----------------------------------------------------------------------
  // Character picker
  // -----------------------------------------------------------------------

  void _openCharacterPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => CharacterPicker(
        characters: _storyCharacters,
        initiallySelected: _selectedCharIds,
        title: 'Characters in Scene',
        onSelectionConfirmed: (selected) {
          setState(() {
            _selectedCharIds =
                selected.map((c) => c.characterId).toList();
          });
        },
        allowEmpty: true,
      ),
    );
  }

  // -----------------------------------------------------------------------
  // Navigation
  // -----------------------------------------------------------------------

  bool get _canProceed =>
      _scenes.isNotEmpty && _scenes.length <= _maxScenes;

  String? get _cantProceedReason {
    if (_scenes.isEmpty) {
      return 'Add at least 1 scene to continue.';
    }
    return null;
  }

  void _goNext() {
    if (!_canProceed) return;
    context.pushNamed('dialogueEditor',
        pathParameters: {'storyId': widget.storyId},);
  }

  // -----------------------------------------------------------------------
  // Build
  // -----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Story loading state
    if (_storyLoading || (_story == null && _storyError == null)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scene Planner')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // Story load error
    if (_storyError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scene Planner')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Failed to load story',
                  style: theme.textTheme.bodyLarge,),
              const SizedBox(height: 8),
              Text(_storyError!, style: theme.textTheme.bodySmall),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: _loadStory,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scene Planner'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          // Prompt Wizard — preview the generated prompt for this scene
          if (_editingSceneId != null)
            IconButton(
              icon: const Icon(Icons.auto_awesome, size: 20),
              tooltip: 'Prompt Wizard',
              onPressed: () {
                context.pushNamed(
                  'promptWizard',
                  pathParameters: {
                    'storyId': widget.storyId,
                    'sceneId': _editingSceneId!,
                  },
                );
              },
            ),
          // Show Add button when not editing a specific scene
          if (_editingSceneId == null && _scenes.isNotEmpty)
            TextButton.icon(
              onPressed: _toggleAddForm,
              icon: Icon(
                _showAddForm ? Icons.close : Icons.add,
                size: 20,
              ),
              label: Text(
                _showAddForm ? 'Cancel' : 'Add Scene',
              ),
            ),
          // Cancel Edit button when editing
          if (_editingSceneId != null)
            TextButton.icon(
              onPressed: _cancelEdit,
              icon: const Icon(Icons.close, size: 20),
              label: const Text('Cancel Edit'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Wizard progress indicator
          const _WizardProgress(currentStep: 3, totalSteps: 5),

          const SizedBox(height: 12),

          // Auto-plan section
          _buildAutoPlanSection(theme),

          const Divider(height: 1),

          // Scene list or empty state
          Expanded(child: _buildSceneList(theme)),

          // Bottom bar
          _buildBottomBar(theme),
        ],
      ),
    );
  }

  Widget _buildAutoPlanSection(ThemeData theme) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Auto-Plan',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Let Dramatix plan your scenes from the premise',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.sceneGray,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (_autoPlanning)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child:
                      CircularProgressIndicator(strokeWidth: 2),
                )
              else
                FilledButton.tonalIcon(
                  onPressed: _autoPlan,
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: Text(
                    _scenes.isEmpty
                        ? 'Generate Scenes'
                        : 'Re-plan',
                  ),
                ),
            ],
          ),
          if (_autoPlanError != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.errorRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      color: AppColors.errorRed, size: 16,),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _autoPlanError!,
                      style: const TextStyle(
                        color: AppColors.errorRed,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSceneList(ThemeData theme) {
    // Auto-plan skeleton loading state
    if (_autoPlanning) {
      return _buildSkeletonCards(theme);
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Failed to load scenes',
                style: theme.textTheme.bodyLarge,),
            const SizedBox(height: 8),
            Text(_error!, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: _loadScenes,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_scenes.isEmpty && !_showAddForm && _editingSceneId == null) {
      return EmptyState(
        icon: Icons.movie_creation_outlined,
        message: 'Your stage is set',
        subtitle:
            'Write the first scene. Use Auto-Plan above or add scenes manually.',
        ctaLabel: 'Add First Scene',
        onCta: _toggleAddForm,
      );
    }

    return Column(
      children: [
        // Add scene inline form
        if (_showAddForm && _editingSceneId == null)
          _buildSceneForm(
            theme: theme,
            title: 'New Scene',
            submitLabel: 'Add Scene',
            onSubmit: _adding ? null : _addScene,
            isLoading: _adding,
          ),

        // Edit scene inline form
        if (_editingSceneId != null)
          _buildSceneForm(
            theme: theme,
            title: 'Edit Scene',
            submitLabel: 'Save Changes',
            onSubmit: _adding ? null : _saveEdit,
            isLoading: _adding,
          ),

        // Divider between form and list
        if ((_showAddForm || _editingSceneId != null) &&
            _scenes.isNotEmpty)
          const Divider(height: 1),

        // Scene list with drag-and-drop reorder
        Expanded(
          child: ReorderableListView.builder(
            itemCount: _scenes.length,
            onReorder: _onReorder,
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, animation) {
              return AnimatedBuilder(
                animation: animation,
                builder: (context, child) {
                  final scale =
                      0.95 + (animation.value * 0.05);
                  return Transform.scale(
                    scale: scale,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(12),
                      child: child,
                    ),
                  );
                },
                child: child,
              );
            },
            itemBuilder: (context, index) {
              final scene = _scenes[index];
              final number = index + 1;
              final isEditing =
                  _editingSceneId == scene.sceneId;

              // Check if any characters in this scene have
              // been removed from the story cast
              final castIds = _storyCharacters
                  .map((c) => c.characterId)
                  .toSet();
              final hasMissingCharacters = scene
                  .charactersPresent
                  .any((id) => !castIds.contains(id));

              return ReorderableDragStartListener(
                key: ValueKey(scene.sceneId),
                index: index,
                child: Column(
                  children: [
                    SceneCard(
                      scene: scene,
                      sceneNumber: number,
                      showDragHandle: true,
                      showCharacterWarning:
                          hasMissingCharacters,
                      highlighted: isEditing,
                      onTap: () => _startEditing(scene),
                      onDelete: () => _deleteScene(scene),
                      onSplit: () => _splitScene(scene),
                      onMergeWithNext:
                          index < _scenes.length - 1
                              ? () =>
                                  _mergeWithNext(scene)
                              : null,
                      onPromptWizard: () {
                        context.pushNamed(
                          'promptWizard',
                          pathParameters: {
                            'storyId': widget.storyId,
                            'sceneId': scene.sceneId,
                          },
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        // Scene count indicator
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            '${_scenes.length} / $_maxScenes scenes',
            style: theme.textTheme.bodySmall?.copyWith(
              color: _scenes.length >= _maxScenes
                  ? AppColors.warningAmber
                  : AppColors.sceneGray,
              fontWeight: _scenes.length >= _maxScenes
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  // -----------------------------------------------------------------------
  // Scene form (used for both add and edit)
  // -----------------------------------------------------------------------

  Widget _buildSceneForm({
    required ThemeData theme,
    required String title,
    required String submitLabel,
    required VoidCallback? onSubmit,
    required bool isLoading,
  }) {
    final characterNames = _selectedCharIds
        .map((id) {
          final char = _storyCharacters
              .where((c) => c.characterId == id)
              .firstOrNull;
          return char?.name ?? id;
        })
        .toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.scriptWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      // Use symmetric horizontal-only margin to reduce vertical footprint
      // and prevent overflow when the form is displayed above the scene list.
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 12),

          // Title
          TextFormField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: 'Scene Title',
              hintText: 'e.g., The Confrontation',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),

          // Location + Time row
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    labelText: 'Location',
                    hintText: 'e.g., Rooftop',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon:
                        Icon(Icons.place, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _timeController,
                  decoration: const InputDecoration(
                    labelText: 'Time of Day',
                    hintText: 'e.g., midnight',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.access_time,
                        size: 18,),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Mood
          TextFormField(
            controller: _moodController,
            decoration: const InputDecoration(
              labelText: 'Mood',
              hintText: 'e.g., tense, joyful, melancholic',
              border: OutlineInputBorder(),
              isDense: true,
              prefixIcon: Icon(Icons.mood, size: 18),
            ),
          ),
          const SizedBox(height: 10),

          // Transition in/out row
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _transitionInController,
                  decoration: const InputDecoration(
                    labelText: 'Transition In',
                    hintText: 'e.g., cut, fade',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon:
                        Icon(Icons.skip_next, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _transitionOutController,
                  decoration: const InputDecoration(
                    labelText: 'Transition Out',
                    hintText: 'e.g., fade, dissolve',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.skip_previous,
                        size: 18,),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Characters
          InkWell(
            onTap: _openCharacterPicker,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.sceneGray),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.people_outline,
                      size: 18, color: AppColors.sceneGray,),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      characterNames.isNotEmpty
                          ? characterNames.join(', ')
                          : 'Tap to select characters...',
                      style: TextStyle(
                        color: characterNames.isNotEmpty
                            ? theme.textTheme.bodyMedium
                                ?.color
                            : AppColors.sceneGray,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right,
                      color: AppColors.sceneGray,),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Scene direction note
          TextFormField(
            controller: _actionsController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Direction Notes (optional)',
              hintText:
                  'e.g., John enters slowly, camera pans to window',
              border: OutlineInputBorder(),
              isDense: true,
              prefixIcon:
                  Icon(Icons.directions_walk, size: 18),
            ),
          ),
          const SizedBox(height: 12),

          // Submit button
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onSubmit,
              icon: isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      _editingSceneId != null
                          ? Icons.save
                          : Icons.add,
                      size: 18,
                    ),
              label: Text(isLoading
                  ? 'Saving...'
                  : submitLabel,),
            ),
          ),
        ],
      ),
    );
  }

  // -----------------------------------------------------------------------
  // Skeleton loading cards (for auto-plan)
  // -----------------------------------------------------------------------

  Widget _buildSkeletonCards(ThemeData theme) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _maxScenes,
      itemBuilder: (context, index) {
        return Card(
          margin:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Scene number skeleton
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.sceneGray
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      // Title skeleton
                      Container(
                        width: double.infinity,
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppColors.sceneGray
                              .withValues(alpha: 0.15),
                          borderRadius:
                              BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Subtitle skeleton
                      Container(
                        width: 160,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.sceneGray
                              .withValues(alpha: 0.1),
                          borderRadius:
                              BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Badge skeleton
                Container(
                  width: 60,
                  height: 20,
                  decoration: BoxDecoration(
                    color: AppColors.sceneGray
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // -----------------------------------------------------------------------
  // Bottom bar
  // -----------------------------------------------------------------------

  Widget _buildBottomBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Row(
        children: [
          // Back button
          OutlinedButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Characters'),
          ),
          const Spacer(),

          // Guidance text
          if (_cantProceedReason != null)
            Flexible(
              child: Text(
                _cantProceedReason!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.warningAmber,
                ),
                textAlign: TextAlign.center,
              ),
            ),

          const Spacer(),

          // Next button
          FilledButton.icon(
            onPressed: _canProceed ? _goNext : null,
            icon: const Icon(Icons.arrow_forward, size: 18),
            label: const Text('Dialogue'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Wizard progress indicator
// ---------------------------------------------------------------------------

class _WizardProgress extends StatelessWidget {
  final int currentStep;
  final int totalSteps;

  const _WizardProgress({
    required this.currentStep,
    required this.totalSteps,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(
            'Step $currentStep of $totalSteps',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.sceneGray,
                ),
          ),
          const Spacer(),
          ...List.generate(totalSteps, (i) {
            final step = i + 1;
            final isActive = step == currentStep;
            final isComplete = step < currentStep;
            return Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Container(
                width: 24,
                height: 4,
                decoration: BoxDecoration(
                  color: isComplete
                      ? AppColors.successGreen
                      : isActive
                          ? AppColors.dramaticCrimson
                          : AppColors.sceneGray
                              .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
