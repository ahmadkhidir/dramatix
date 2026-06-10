/// Scene Studio — Wizard Step 3 of 3.
///
/// The central creative workspace where each scene is built, generated,
/// and reviewed — all in one view. The main canvas shows only the
/// active scene's dialogue editor. Swipe left/right to navigate between
/// scenes. Scene management (list, add, edit, reorder, split/merge,
/// auto-plan), character picker, and scene details live in an end
/// drawer. Scene editing opens in a bottom modal.
///
/// See docs/Dramatix/screens.md#9-scene-studio--per-scene-builder for spec.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/scene.dart' as scene_model;
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/core/widgets/dialogue_line.dart';
import 'package:dramatix/core/widgets/wizard_progress.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';
import 'package:dramatix/features/scenes/presentation/widgets/dialogue_helpers.dart';
import 'package:dramatix/features/scenes/presentation/widgets/generate_modal.dart';
import 'package:dramatix/features/scenes/presentation/widgets/scene_form_modal.dart';
import 'package:dramatix/features/scenes/presentation/widgets/scene_studio_drawer.dart';

/// Wizard step labels for the 3-step creation flow.
const List<String> _wizardLabels = [
  'Story Setup',
  'Cast Characters',
  'Scene Studio',
];

// ---------------------------------------------------------------------------
// Scene Studio Screen
// ---------------------------------------------------------------------------

class SceneStudioScreen extends StatefulWidget {
  const SceneStudioScreen(
      {super.key, required this.storyId, this.initialSceneId});
  final String storyId;

  /// If provided, the studio opens with this scene selected.
  final String? initialSceneId;

  @override
  State<SceneStudioScreen> createState() => _SceneStudioScreenState();
}

class _SceneStudioScreenState extends State<SceneStudioScreen> {
  // ── Services ────────────────────────────────────────────────────
  late final SceneRepository _sceneRepo;
  late final CharacterRepository _charRepo;

  final _scaffoldKey = GlobalKey<ScaffoldState>();

  // ── Data ────────────────────────────────────────────────────────
  var _isLoading = true;
  var _isSaving = false;
  String? _errorMessage;

  List<scene_model.Scene> _scenes = [];
  Map<String, Character> _characters = {};
  int _currentIndex = 0;
  final Map<String, List<LineState>> _dialogueStates = {};
  final Map<String, String?> _lastSavedHashes = {};
  String? _previewPlayingKey;

  // Scene form state
  var _autoPlanning = false;

  // ── Lifecycle ───────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _sceneRepo = context.read<SceneRepository>();
    _charRepo = context.read<CharacterRepository>();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final scenes = await _sceneRepo.listScenes(widget.storyId);
      final chars = await _charRepo.listByStory(widget.storyId);
      final charMap = <String, Character>{};
      for (final c in chars) {
        charMap[c.characterId] = c;
      }
      final states = <String, List<LineState>>{};
      final hashes = <String, String?>{};
      for (final s in scenes) {
        final lines = s.dialogueScript
            .map((dl) => LineState.fromDialogueLine(dl))
            .toList();
        states[s.sceneId] = lines;
        hashes[s.sceneId] = hashLines(lines);
      }
      if (!mounted) return;
      setState(() {
        _scenes = scenes;
        _characters = charMap;
        _dialogueStates
          ..clear()
          ..addAll(states);
        _lastSavedHashes
          ..clear()
          ..addAll(hashes);
        _isLoading = false;
        if (_currentIndex >= _scenes.length && _scenes.isNotEmpty) {
          _currentIndex = 0;
        }
        // Jump to initial scene if provided.
        if (widget.initialSceneId != null) {
          final idx =
              _scenes.indexWhere((s) => s.sceneId == widget.initialSceneId);
          if (idx != -1) _currentIndex = idx;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load scenes: $e';
      });
    }
  }

  // ── Computed properties ─────────────────────────────────────────

  scene_model.Scene? get _currentScene =>
      _scenes.isNotEmpty && _currentIndex < _scenes.length
          ? _scenes[_currentIndex]
          : null;

  List<LineState> get _currentLines {
    final s = _currentScene;
    if (s == null) return [];
    return _dialogueStates[s.sceneId] ?? [];
  }

  List<Character> get _currentChars {
    final s = _currentScene;
    if (s == null) return [];
    return s.charactersPresent
        .map((id) => _characters[id])
        .whereType<Character>()
        .toList();
  }

  int get _currentDuration => estimateDuration(_currentLines);

  bool get _hasUnsavedChanges {
    final s = _currentScene;
    if (s == null) return false;
    return hashLines(_currentLines) != _lastSavedHashes[s.sceneId];
  }

  bool get _hasContent => _scenes.isNotEmpty && _currentScene != null;

  bool get _canGoNext => _currentIndex < _scenes.length - 1;
  bool get _canGoPrev => _currentIndex > 0;

  void _quickSwitch(String charId) {
    final lines = _currentLines;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (lines[i].lineText.isEmpty) {
        setState(() => lines[i].speakerId = charId);
        return;
      }
    }
    _addLine(speakerId: charId);
  }

  // ── Line CRUD ───────────────────────────────────────────────────

  void _addLine({String speakerId = '', scene_model.DialogueEmotion emotion = scene_model.DialogueEmotion.neutral}) {
    final s = _currentScene;
    if (s == null) return;
    setState(() {
      _dialogueStates[s.sceneId]!.add(LineState(
        speakerId: speakerId,
        lineText: '',
        emotion: emotion,
      ));
    });
  }

  void _deleteLine(int i) {
    final s = _currentScene;
    if (s == null) return;
    setState(() => _dialogueStates[s.sceneId]!.removeAt(i));
  }

  void _onReorder(int old, int n) {
    final s = _currentScene;
    if (s == null) return;
    setState(() {
      final list = _dialogueStates[s.sceneId]!;
      // onReorderItem adjusts newIndex for removed items automatically.
      list.insert(n, list.removeAt(old));
    });
  }

  // ── Save ────────────────────────────────────────────────────────

  Future<void> _saveDialogue() async {
    final s = _currentScene;
    if (s == null) return;
    setState(() => _isSaving = true);
    try {
      final lines = _currentLines;
      final json = lines.map((l) => l.toJson()).toList();
      final dur = estimateDuration(lines);
      final primary = detectPrimarySpeaker(lines);
      await _sceneRepo.saveDialogue(
        s.sceneId,
        dialogueScript: json,
        estimatedDurationSec: dur,
        primarySpeaker: primary,
      );
      setState(() {
        _lastSavedHashes[s.sceneId] = hashLines(lines);
        final idx = _scenes.indexWhere((x) => x.sceneId == s.sceneId);
        if (idx != -1) {
          _scenes[idx] = _scenes[idx].copyWith(
            estimatedDurationSec: dur,
            primarySpeaker: primary,
            dialogueScript: lines
                .map((l) => scene_model.DialogueLine(
                      speakerId: l.speakerId,
                      lineText: l.lineText,
                      emotion: l.emotion,
                      pauseBeforeMs: l.pauseBeforeMs,
                      pauseAfterMs: l.pauseAfterMs,
                      intensity: l.intensity,
                    ))
                .toList(),
          );
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dialogue saved'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Scene navigation ────────────────────────────────────────────

  /// Switch to a different scene index. Shows unsaved-changes dialog
  /// if needed. Animates the transition.
  void _goToScene(int target) {
    if (target == _currentIndex) return;
    if (target < 0 || target >= _scenes.length) return;

    if (_hasUnsavedChanges) {
      _showUnsavedSwitchDialog(target);
    } else {
      setState(() => _currentIndex = target);
    }
  }

  void _goNextScene() => _goToScene(_currentIndex + 1);
  void _goPrevScene() => _goToScene(_currentIndex - 1);

  // ── Voice preview (placeholder) ─────────────────────────────────

  void _voicePreview(int i) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Voice preview coming soon')),
    );
  }

  // ── Generate scene modal ────────────────────────────────────────

  /// Shows a bottom modal sheet with generation controls and export.
  void _openGenerateModal() {
    if (_scenes.isEmpty) return;

    // Build a map of scene ID → line count for the modal header.
    final lineCounts = <String, int>{};
    for (final entry in _dialogueStates.entries) {
      lineCounts[entry.key] = entry.value.length;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GenerateModal(
        scenes: _scenes,
        initialIndex: _currentIndex,
        dialogueLineCounts: lineCounts,
      ),
    );
  }

  // ── Navigation ──────────────────────────────────────────────────

  void _goBack() {
    if (_hasUnsavedChanges) {
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unsaved Changes'),
          content: const Text(
            'You have unsaved dialogue changes. Discard them and go back?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Editing'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx, true);
                context.pop();
              },
              child: const Text('Discard'),
            ),
          ],
        ),
      );
    } else {
      context.pop();
    }
  }

  // ── Scene CRUD (via bottom modal) ───────────────────────────────

  /// Opens a bottom modal to add a new scene or edit an existing one.
  void _openSceneForm({scene_model.Scene? scene}) {
    final allChars = _characters.values.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SceneFormModal(
        storyId: widget.storyId,
        scene: scene,
        characters: allChars,
        onSaved: () => _reloadScenes(),
      ),
    );
  }

  /// Reload scenes from the API after a mutation.
  Future<void> _reloadScenes() async {
    try {
      final scenes = await _sceneRepo.listScenes(widget.storyId);
      if (!mounted) return;

      // Preserve dialogue state for existing scenes.
      for (final s in scenes) {
        _dialogueStates.putIfAbsent(s.sceneId, () {
          return s.dialogueScript
              .map((dl) => LineState.fromDialogueLine(dl))
              .toList();
        });
        _lastSavedHashes.putIfAbsent(s.sceneId, () {
          final lines = _dialogueStates[s.sceneId]!;
          return hashLines(lines);
        });
      }

      setState(() {
        _scenes = scenes;
        // Clamp current index if necessary.
        if (_currentIndex >= _scenes.length && _scenes.isNotEmpty) {
          _currentIndex = _scenes.length - 1;
        } else if (_scenes.isEmpty) {
          _currentIndex = 0;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reload scenes: $e')),
        );
      }
    }
  }

  /// Delete a scene with confirmation.
  Future<void> _deleteScene(scene_model.Scene scene) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Scene'),
        content: Text('Delete "${scene.title ?? "Scene ${scene.index + 1}"}"? '
            'This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _sceneRepo.deleteScene(scene.sceneId);
      // Clean up local state.
      _dialogueStates.remove(scene.sceneId);
      _lastSavedHashes.remove(scene.sceneId);
      await _reloadScenes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete scene: $e')),
        );
      }
    }
  }

  /// Split a scene into two.
  Future<void> _splitScene(scene_model.Scene scene) async {
    try {
      await _sceneRepo.splitScene(scene.sceneId);
      await _reloadScenes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to split scene: $e')),
        );
      }
    }
  }

  /// Merge a scene with the next one.
  Future<void> _mergeScene(scene_model.Scene scene) async {
    final idx = _scenes.indexWhere((s) => s.sceneId == scene.sceneId);
    if (idx == -1 || idx >= _scenes.length - 1) return;
    final nextId = _scenes[idx + 1].sceneId;
    try {
      await _sceneRepo.mergeScenes([scene.sceneId, nextId]);
      await _reloadScenes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to merge scenes: $e')),
        );
      }
    }
  }

  /// Reorder scenes after a drag in the drawer.
  Future<void> _reorderScenes(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final reordered = List<scene_model.Scene>.from(_scenes);
    final item = reordered.removeAt(oldIndex);
    // onReorderItem adjusts newIndex for the removed item automatically.
    reordered.insert(newIndex, item);

    // Optimistic update.
    setState(() => _scenes = reordered);

    try {
      final sceneOrder = reordered.map((s) => s.sceneId).toList();
      await _sceneRepo.reorderScenes(widget.storyId, sceneOrder);
      // Reload to get correct indices from server.
      await _reloadScenes();
    } catch (e) {
      // Revert on failure.
      await _reloadScenes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reorder: $e')),
        );
      }
    }
  }

  /// Auto-plan scenes from the story premise.
  Future<void> _autoPlan() async {
    final confirmed = _scenes.isNotEmpty
        ? await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Replace existing scenes?'),
              content:
                  const Text('Auto-plan will replace all existing scenes.'),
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
          )
        : true;

    if (confirmed != true) return;

    setState(() {
      _autoPlanning = true;
    });

    try {
      final charIds = _characters.values.map((c) => c.characterId).toList();
      await _sceneRepo.autoPlan(
        storyId: widget.storyId,
        premise: '', // Backend reads from the story record.
        characterIds: charIds,
      );
      await _reloadScenes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Auto-plan failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _autoPlanning = false);
    }
  }

  // ── Unsaved switch dialog ──────────────────────────────────────

  void _showUnsavedSwitchDialog(int target) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text(
            'You have unsaved dialogue changes. Save before switching?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx, true);
              setState(() => _currentIndex = target);
            },
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _saveDialogue().then((_) {
                if (mounted) setState(() => _currentIndex = target);
              });
            },
            child: const Text('Save & Switch'),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Build
  // ═══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _goBack();
      },
      child: Scaffold(
        key: _scaffoldKey,
        endDrawer: _hasContent
            ? SceneStudioDrawer(
                activeScene: _currentScene!,
                scenes: _scenes,
                currentIndex: _currentIndex,
                dialogueStates: _dialogueStates,
                durationSec: _currentDuration,
                lineCount: _currentLines.length,
                charactersInScene: _currentChars,
                autoPlanning: _autoPlanning,
                onCloseDrawer: () =>
                    _scaffoldKey.currentState?.closeEndDrawer(),
                onGoToScene: _goToScene,
                onAddScene: () {
                  _scaffoldKey.currentState?.closeEndDrawer();
                  _openSceneForm();
                },
                onEditScene: (scene) {
                  _scaffoldKey.currentState?.closeEndDrawer();
                  _openSceneForm(scene: scene);
                },
                onAutoPlan: _autoPlan,
                onSplitScene: _splitScene,
                onMergeScene: _mergeScene,
                onDeleteScene: _deleteScene,
                onReorderScenes: _reorderScenes,
                onQuickSelectCharacter: _quickSwitch,
              )
            : null,
        appBar: _buildAppBar(theme),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? _buildErrorState(theme)
                : _scenes.isEmpty
                    ? _buildEmptyState(theme)
                    : _buildBody(theme),
      ),
    );
  }

  // ── AppBar ──────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    final total = _scenes.length;
    final current = _currentIndex + 1;

    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: _goBack,
        tooltip: 'Back to Scene Planner',
      ),
      title: Text(
        total > 0 ? 'Scene $current of $total' : 'Scene Studio',
        style: theme.textTheme.titleMedium,
      ),
      actions: [
        // Scene info + drawer toggle
        IconButton(
          icon: const Icon(Icons.menu_open),
          tooltip: 'Scenes & Info',
          onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
        ),
      ],
    );
  }

  // ── Error ───────────────────────────────────────────────────────

  Widget _buildErrorState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppColors.errorRed),
            const SizedBox(height: 16),
            Text('Something went wrong', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(_errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.sceneGray)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Empty ───────────────────────────────────────────────────────

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.theater_comedy,
                size: 64,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2)),
            const SizedBox(height: 16),
            Text('No Scenes Yet', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Outline your scenes in the Scene Planner\nbefore building them here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Back to Scene Planner'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Main body ───────────────────────────────────────────────────

  Widget _buildBody(ThemeData theme) {
    final s = _currentScene;
    if (s == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Wizard progress
        const WizardProgress(
          currentStep: 3,
          totalSteps: 3,
          stepLabels: _wizardLabels,
        ),
        const SizedBox(height: 4),

        // Scene indicator + swipe hint
        _buildSceneIndicator(theme),

        // Dialogue area — main canvas, swipeable
        Expanded(
          child: GestureDetector(
            onHorizontalDragEnd: (d) {
              if (d.primaryVelocity == null) return;
              if (d.primaryVelocity! < -300 && _canGoNext) {
                _goNextScene();
              } else if (d.primaryVelocity! > 300 && _canGoPrev) {
                _goPrevScene();
              }
            },
            child: _buildDialogueArea(theme),
          ),
        ),

        // Bottom bar
        _buildBottomBar(theme),
      ],
    );
  }

  /// A slim scene indicator showing "Scene 1 / 3  ← swipe →".
  Widget _buildSceneIndicator(ThemeData theme) {
    final s = _currentScene;
    if (s == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_canGoPrev)
            Icon(Icons.chevron_left,
                size: 16, color: AppColors.sceneGray.withValues(alpha: 0.4)),
          const SizedBox(width: 6),
          Text(
            s.title ?? 'Scene ${s.index + 1}',
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.dramaticCrimson,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (s.settingSummary.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              s.settingSummary,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.sceneGray,
                fontSize: 10,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(width: 6),
          if (_canGoNext)
            Icon(Icons.chevron_right,
                size: 16, color: AppColors.sceneGray.withValues(alpha: 0.4)),
        ],
      ),
    );
  }

  // ── Dialogue area ───────────────────────────────────────────────

  Widget _buildDialogueArea(ThemeData theme) {
    final lines = _currentLines;

    if (lines.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chat_bubble_outline,
                  size: 48,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.15)),
              const SizedBox(height: 12),
              Text(
                'Write the first line.\nWho\'s speaking?',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _addLine(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add First Line'),
              ),
            ],
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: lines.length,
      onReorderItem: _onReorder,
      buildDefaultDragHandles: false,
      itemBuilder: (context, i) {
        final line = lines[i];
        return Padding(
          key: line.key,
          padding: const EdgeInsets.only(bottom: 4),
          child: DialogueLineWidget(
            index: i,
            speakerId: line.speakerId,
            lineText: line.lineText,
            emotion: line.emotion,
            pauseBeforeMs: line.pauseBeforeMs,
            pauseAfterMs: line.pauseAfterMs,
            intensity: line.intensity,
            availableCharacters: _currentChars,
            onSpeakerChanged: (v) => setState(() => line.speakerId = v),
            onTextChanged: (v) => setState(() => line.lineText = v),
            onEmotionChanged: (v) => setState(() => line.emotion = v),
            onPauseBeforeChanged: (v) => setState(() => line.pauseBeforeMs = v),
            onPauseAfterChanged: (v) => setState(() => line.pauseAfterMs = v),
            onDelete: () => _deleteLine(i),
            onPreviewVoice: () => _voicePreview(i),
            isPreviewPlaying: _previewPlayingKey == line.key.toString(),
          ),
        );
      },
    );
  }

  // ── Bottom bar ──────────────────────────────────────────────────

  Widget _buildBottomBar(ThemeData theme) {
    final dur = _currentDuration;
    final hasLines = _currentLines.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.15),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Duration
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.timer_outlined,
                    size: 16, color: AppColors.stageGold),
                const SizedBox(width: 6),
                Text(
                  'Estimated duration: ${formatDuration(dur)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.stageGold,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (dur > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    '(${_currentLines.length} ${_currentLines.length == 1 ? "line" : "lines"})',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: AppColors.sceneGray),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),

            // Buttons
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => _addLine(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Line'),
                ),
                const Spacer(),
                if (hasLines)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: OutlinedButton.icon(
                      onPressed: _isSaving ? null : _saveDialogue,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Save'),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: hasLines ? _openGenerateModal : null,
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('Generate Scene'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
