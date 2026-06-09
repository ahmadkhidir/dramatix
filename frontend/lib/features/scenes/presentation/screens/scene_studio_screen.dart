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

import 'dart:math' show max;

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

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

const double _secondsPerWord = 0.35;
const double _minSecondsPerLine = 1.0;

/// Wizard step labels for the 3-step creation flow.
const List<String> _wizardLabels = [
  'Story Setup',
  'Cast Characters',
  'Scene Studio',
];

// ---------------------------------------------------------------------------
// Mutable dialogue line state
// ---------------------------------------------------------------------------

class _LineState {
  _LineState({
    required this.speakerId,
    required this.lineText,
    this.emotion = 'neutral',
    this.pauseBeforeMs = 0,
    this.pauseAfterMs = 0,
    this.intensity = 'medium',
  });

  String speakerId;
  String lineText;
  String emotion;
  int pauseBeforeMs;
  int pauseAfterMs;
  String intensity;

  final UniqueKey key = UniqueKey();

  Map<String, dynamic> toJson() => {
        'speaker_id': speakerId,
        'line_text': lineText,
        'emotion': emotion,
        'pause_before_ms': pauseBeforeMs,
        'pause_after_ms': pauseAfterMs,
        'intensity': intensity,
      };

  factory _LineState.fromDialogueLine(scene_model.DialogueLine dl) =>
      _LineState(
        speakerId: dl.speakerId,
        lineText: dl.lineText,
        emotion: dl.emotion,
        pauseBeforeMs: dl.pauseBeforeMs,
        pauseAfterMs: dl.pauseAfterMs,
        intensity: dl.intensity,
      );
}

// ---------------------------------------------------------------------------
// Duration estimation
// ---------------------------------------------------------------------------

int _estimateDuration(List<_LineState> lines) {
  if (lines.isEmpty) return 0;
  double words = 0;
  double pause = 0;
  for (final l in lines) {
    words += l.lineText.trim().isNotEmpty
        ? l.lineText.trim().split(RegExp(r'\s+')).length
        : 0;
    pause += (l.pauseBeforeMs + l.pauseAfterMs) / 1000.0;
  }
  final sec = words * _secondsPerWord + pause;
  final floor = lines.length * _minSecondsPerLine;
  return max(sec, floor).ceil().clamp(1, 999999);
}

String _formatDuration(int s) {
  if (s <= 0) return '--';
  final m = s ~/ 60;
  final sec = s % 60;
  return m > 0 ? '${m}m ${sec}s' : '${sec}s';
}

// ---------------------------------------------------------------------------
// Scene Studio Screen
// ---------------------------------------------------------------------------

class SceneStudioScreen extends StatefulWidget {
  const SceneStudioScreen({super.key, required this.storyId, this.initialSceneId});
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
  final Map<String, List<_LineState>> _dialogueStates = {};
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
      final states = <String, List<_LineState>>{};
      final hashes = <String, String?>{};
      for (final s in scenes) {
        final lines = s.dialogueScript
            .map((dl) => _LineState.fromDialogueLine(dl))
            .toList();
        states[s.sceneId] = lines;
        hashes[s.sceneId] = _hashLines(lines);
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
          final idx = _scenes.indexWhere(
              (s) => s.sceneId == widget.initialSceneId);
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

  List<_LineState> get _currentLines {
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

  int get _currentDuration => _estimateDuration(_currentLines);

  bool get _hasUnsavedChanges {
    final s = _currentScene;
    if (s == null) return false;
    return _hashLines(_currentLines) != _lastSavedHashes[s.sceneId];
  }

  bool get _hasContent => _scenes.isNotEmpty && _currentScene != null;

  bool get _canGoNext => _currentIndex < _scenes.length - 1;
  bool get _canGoPrev => _currentIndex > 0;

  // ── Helpers ─────────────────────────────────────────────────────

  String _hashLines(List<_LineState> lines) {
    final b = StringBuffer();
    for (final l in lines) {
      b.write(
        '${l.speakerId}|${l.lineText}|${l.emotion}|'
        '${l.pauseBeforeMs}|${l.pauseAfterMs}',
      );
    }
    return b.toString();
  }

  String? _detectPrimarySpeaker(List<_LineState> lines) {
    if (lines.isEmpty) return null;
    final counts = <String, int>{};
    for (final l in lines) {
      if (l.speakerId.isNotEmpty) {
        counts[l.speakerId] = (counts[l.speakerId] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return null;
    return counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
  }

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

  String? _primaryRefUrl(Character c) =>
      c.referenceImages.isNotEmpty ? c.referenceImages.first.imageUrl : null;

  // ── Line CRUD ───────────────────────────────────────────────────

  void _addLine({String speakerId = '', String emotion = 'neutral'}) {
    final s = _currentScene;
    if (s == null) return;
    setState(() {
      _dialogueStates[s.sceneId]!.add(_LineState(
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
      if (n > old) n--;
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
      final dur = _estimateDuration(lines);
      final primary = _detectPrimarySpeaker(lines);
      await _sceneRepo.saveDialogue(
        s.sceneId,
        dialogueScript: json,
        estimatedDurationSec: dur,
        primarySpeaker: primary,
      );
      setState(() {
        _lastSavedHashes[s.sceneId] = _hashLines(lines);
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
    final s = _currentScene;
    if (s == null) return;

    final dur = _currentDuration;
    final lineCount = _currentLines.length;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) =>
          _GenerateModal(scene: s, durationSec: dur, lineCount: lineCount),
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
    final allChars =
        _characters.values.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SceneFormModal(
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
              .map((dl) => _LineState.fromDialogueLine(dl))
              .toList();
        });
        _lastSavedHashes.putIfAbsent(s.sceneId, () {
          final lines = _dialogueStates[s.sceneId]!;
          return _hashLines(lines);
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
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.errorRed),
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
    reordered.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, item);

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
              content: const Text(
                  'Auto-plan will replace all existing scenes.'),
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
      final charIds =
          _characters.values.map((c) => c.characterId).toList();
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
        content:
            const Text('You have unsaved dialogue changes. Save before switching?'),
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
        endDrawer: _hasContent ? _buildEndDrawer(theme) : null,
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
              style: theme.textTheme.bodyMedium
                  ?.copyWith(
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
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: 0.15)),
              const SizedBox(height: 12),
              Text(
                'Write the first line.\nWho\'s speaking?',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: 0.5),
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
      onReorder: _onReorder,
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
            onPauseBeforeChanged: (v) =>
                setState(() => line.pauseBeforeMs = v),
            onPauseAfterChanged: (v) =>
                setState(() => line.pauseAfterMs = v),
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
                  'Estimated duration: ${_formatDuration(dur)}',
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
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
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

  // ═══════════════════════════════════════════════════════════════════
  // End Drawer — Scenes, Characters, Scene Info
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildEndDrawer(ThemeData theme) {
    final active = _currentScene;
    if (active == null) return const SizedBox.shrink();

    final duration = _currentDuration;
    final lineCount = _currentLines.length;
    final chars = _currentChars;

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.82,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ──────────────────────────────────────────
            _drawerHeader(theme, active),

            // ── Action buttons ──────────────────────────────────
            _buildDrawerActions(theme),

            const Divider(height: 1),

            // ── Draggable scene list ────────────────────────────
            Expanded(
              child: _scenes.isEmpty
                  ? _buildDrawerEmptyScenes(theme)
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      itemCount: _scenes.length,
                      onReorder: _reorderScenes,
                      buildDefaultDragHandles: false,
                      proxyDecorator: (child, index, animation) {
                        return Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(10),
                          child: child,
                        );
                      },
                      itemBuilder: (context, i) {
                        final sc = _scenes[i];
                        final isActive = i == _currentIndex;
                        final hasDialogue =
                            (_dialogueStates[sc.sceneId]
                                    ?.isNotEmpty ??
                                false);
                        return _drawerSceneRow(
                          key: ValueKey(sc.sceneId),
                          theme: theme,
                          scene: sc,
                          index: i,
                          isActive: isActive,
                          hasDialogue: hasDialogue,
                        );
                      },
                    ),
            ),

            const Divider(height: 1),

            // ── Characters + Details below ──────────────────────
            _buildDrawerBottomSheet(theme, chars, active, duration,
                lineCount),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerActions(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          // Auto-Plan
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _autoPlanning ? null : _autoPlan,
              icon: _autoPlanning
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child:
                          CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome, size: 16),
              label: Text(
                  _autoPlanning ? 'Planning...' : 'Auto-Plan'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.stageGold,
                minimumSize: const Size(0, 38),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Add Scene
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () {
                _scaffoldKey.currentState?.closeEndDrawer();
                _openSceneForm();
              },
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add Scene'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerEmptyScenes(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.list_alt,
                size: 40,
                color: AppColors.sceneGray.withValues(alpha: 0.3)),
            const SizedBox(height: 8),
            Text('No scenes yet',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.sceneGray)),
            const SizedBox(height: 4),
            Text('Use Auto-Plan or Add Scene above.',
                style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.sceneGray,
                    fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerBottomSheet(
    ThemeData theme,
    List<Character> chars,
    scene_model.Scene active,
    int duration,
    int lineCount,
  ) {
    return SizedBox(
      height: 220,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Characters ───────────────────────────────────────
          _drawerSectionLabel(theme,
              'Characters', Icons.people_outline,
              '${chars.length} in scene'),
          const SizedBox(height: 6),
          if (chars.isEmpty)
            Text(
              'Establishing shot — no characters in this scene.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.sceneGray,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            ...chars.map((ch) => _drawerCharRow(theme, ch)),

          const Divider(height: 20),

          // ── Scene Details ────────────────────────────────────
          _buildSceneDetailsCard(theme, active, duration, lineCount),
        ],
      ),
    );
  }

  /// A polished card showing the active scene's details.
  Widget _buildSceneDetailsCard(
    ThemeData theme,
    scene_model.Scene active,
    int duration,
    int lineCount,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Section label ───────────────────────────────────
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppColors.dramaticCrimson
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.info_outline,
                    size: 14, color: AppColors.dramaticCrimson),
              ),
              const SizedBox(width: 8),
              Text(
                'Scene Details',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Setting ─────────────────────────────────────────
          _detailTile(
            icon: Icons.place_outlined,
            iconColor: AppColors.stageGold,
            title: 'Setting',
            body: active.settingSummary.isNotEmpty
                ? active.settingSummary
                : 'No setting defined.',
            muted: active.settingSummary.isEmpty,
          ),
          const SizedBox(height: 10),

          // ── Mood ────────────────────────────────────────────
          Row(
            children: [
              const SizedBox(width: 2),
              Icon(Icons.mood, size: 15,
                  color: _moodColor(active.mood)),
              const SizedBox(width: 8),
              Text('Mood',
                  style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.sceneGray)),
              const Spacer(),
              if (active.mood != null &&
                  active.mood!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: _moodColor(active.mood)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _moodColor(active.mood)
                          .withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    active.mood!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: _moodColor(active.mood),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                )
              else
                Text('None',
                    style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.sceneGray,
                        fontStyle: FontStyle.italic)),
            ],
          ),
          const SizedBox(height: 10),

          // ── Transitions ─────────────────────────────────────
          if ((active.transitionIn != null &&
                  active.transitionIn!.isNotEmpty) ||
              (active.transitionOut != null &&
                  active.transitionOut!.isNotEmpty)) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.sceneGray
                    .withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.play_arrow,
                                size: 13, color: AppColors.sceneGray),
                            const SizedBox(width: 4),
                            Text('In',
                                style: theme
                                    .textTheme.labelSmall
                                    ?.copyWith(
                                        color: AppColors.sceneGray,
                                        fontSize: 10)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          active.transitionIn ?? '—',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.arrow_forward,
                        size: 14,
                        color: AppColors.sceneGray
                            .withValues(alpha: 0.3)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.stop,
                                size: 13, color: AppColors.sceneGray),
                            const SizedBox(width: 4),
                            Text('Out',
                                style: theme
                                    .textTheme.labelSmall
                                    ?.copyWith(
                                        color: AppColors.sceneGray,
                                        fontSize: 10)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          active.transitionOut ?? '—',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // ── Metrics: Duration + Lines ───────────────────────
          Row(
            children: [
              Expanded(
                child: _metricCard(theme, Icons.timer_outlined,
                    _formatDuration(duration), 'Duration'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metricCard(
                    theme,
                    Icons.menu_book,
                    '$lineCount ${lineCount == 1 ? "line" : "lines"}',
                    'Lines'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A compact stat card for metrics (duration, lines).
  Widget _metricCard(
      ThemeData theme, IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16,
              color: AppColors.stageGold.withValues(alpha: 0.7)),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.sceneGray,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  /// A labeled detail tile with icon, title, and body text.
  Widget _detailTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String body,
    bool muted = false,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 2),
        Icon(icon, size: 15, color: iconColor),
        const SizedBox(width: 8),
        Text(title,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.sceneGray)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            body,
            style: (muted
                    ? theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.sceneGray,
                        fontStyle: FontStyle.italic,
                      )
                    : theme.textTheme.labelSmall)
                ?.copyWith(fontWeight: muted ? null : FontWeight.w500),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  /// Return a color for a given mood string.
  Color _moodColor(String? mood) {
    if (mood == null || mood.isEmpty) return AppColors.sceneGray;
    final m = mood.toLowerCase();
    if (m.contains('tense') || m.contains('angry') || m.contains('dark')) {
      return const Color(0xFFC62828);
    }
    if (m.contains('joyful') || m.contains('happy') || m.contains('upbeat')) {
      return const Color(0xFFF5A623);
    }
    if (m.contains('sad') || m.contains('melancholic') ||
        m.contains('somber')) {
      return const Color(0xFF1565C0);
    }
    if (m.contains('romantic') || m.contains('loving')) {
      return const Color(0xFFC2185B);
    }
    if (m.contains('peaceful') || m.contains('calm') ||
        m.contains('serene')) {
      return const Color(0xFF2E7D32);
    }
    if (m.contains('mysterious') || m.contains('suspense')) {
      return const Color(0xFF7B1FA2);
    }
    return AppColors.stageGold;
  }

  // ── Drawer sub-widgets ──────────────────────────────────────────

  Widget _drawerHeader(ThemeData theme, scene_model.Scene active) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.dramaticCrimson.withValues(alpha: 0.04),
        border: Border(
          bottom: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.dramaticCrimson.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              '${active.index + 1}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.dramaticCrimson,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active.title ?? 'Scene ${active.index + 1}',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'All Scenes & Info',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.sceneGray),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                _scaffoldKey.currentState?.closeEndDrawer(),
          ),
        ],
      ),
    );
  }

  Widget _drawerSectionLabel(
      ThemeData theme, String label, IconData icon,
      [String? subtitle]) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.sceneGray),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.sceneGray,
            letterSpacing: 0.5,
          ),
        ),
        if (subtitle != null) ...[
          const Spacer(),
          Text(
            subtitle,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.sceneGray),
          ),
        ],
      ],
    );
  }

  /// A tappable row for a scene in the drawer.
  /// A draggable scene row in the drawer with tap-to-switch,
  /// edit button, and popup menu for split/merge/delete.
  Widget _drawerSceneRow({
    Key? key,
    required ThemeData theme,
    required scene_model.Scene scene,
    required int index,
    required bool isActive,
    required bool hasDialogue,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: isActive
            ? AppColors.dramaticCrimson.withValues(alpha: 0.06)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            _scaffoldKey.currentState?.closeEndDrawer();
            _goToScene(index);
          },
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: [
                // Drag handle
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.drag_handle,
                        size: 18, color: AppColors.sceneGray),
                  ),
                ),

                // Scene number badge
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.dramaticCrimson
                        : AppColors.sceneGray.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${scene.index + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color:
                          isActive ? Colors.white : AppColors.sceneGray,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Title + setting
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scene.title ?? 'Scene ${scene.index + 1}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: isActive
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (scene.settingSummary.isNotEmpty)
                        Text(
                          scene.settingSummary,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.sceneGray,
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),

                // Dialogue indicator
                if (hasDialogue)
                  const Padding(
                    padding: EdgeInsets.only(right: 2),
                    child: Icon(Icons.menu_book,
                        size: 12, color: AppColors.stageGold),
                  ),

                // Edit button
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                      minWidth: 28, minHeight: 28),
                  tooltip: 'Edit scene',
                  onPressed: () {
                    _scaffoldKey.currentState?.closeEndDrawer();
                    _openSceneForm(scene: scene);
                  },
                ),

                // Popup menu (split/merge/delete)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 16),
                  color: AppColors.sceneGray,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                      minWidth: 28, minHeight: 28),
                  tooltip: 'Scene actions',
                  onSelected: (v) {
                    switch (v) {
                      case 'split':
                        _splitScene(scene);
                      case 'merge':
                        _mergeScene(scene);
                      case 'delete':
                        _deleteScene(scene);
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'split',
                      child: Row(children: [
                        Icon(Icons.call_split,
                            size: 18, color: AppColors.sceneGray),
                        SizedBox(width: 8),
                        Text('Split Scene'),
                      ]),
                    ),
                    if (index < _scenes.length - 1)
                      const PopupMenuItem(
                        value: 'merge',
                        child: Row(children: [
                          Icon(Icons.merge,
                              size: 18, color: AppColors.sceneGray),
                          SizedBox(width: 8),
                          Text('Merge with Next'),
                        ]),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        Icon(Icons.delete_outline,
                            size: 18, color: AppColors.errorRed),
                        SizedBox(width: 8),
                        Text('Delete Scene',
                            style:
                                TextStyle(color: AppColors.errorRed)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A character row in the drawer with quick-select.
  Widget _drawerCharRow(ThemeData theme, Character ch) {
    final avatarUrl = _primaryRefUrl(ch);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            _scaffoldKey.currentState?.closeEndDrawer();
            _quickSwitch(ch.characterId);
          },
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.dramaticCrimson
                      .withValues(alpha: 0.12),
                  backgroundImage:
                      avatarUrl != null ? NetworkImage(avatarUrl) : null,
                  child: avatarUrl == null
                      ? Text(
                          ch.name.isNotEmpty
                              ? ch.name[0].toUpperCase()
                              : '?',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.dramaticCrimson,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ch.name,
                    style: theme.textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                Text(
                  'Tap to cast',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.sceneGray, fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Generate Modal — bottom sheet for generation + export
// ═══════════════════════════════════════════════════════════════════════

/// Bottom modal sheet shown when the user taps "Generate Scene".
///
/// Contains the generation launch controls, cost preview, progress
/// placeholder, and the Export Story action (moved here from the
/// main bottom bar).
class _GenerateModal extends StatelessWidget {
  const _GenerateModal({
    required this.scene,
    required this.durationSec,
    required this.lineCount,
  });

  final scene_model.Scene scene;
  final int durationSec;
  final int lineCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Drag handle ─────────────────────────────────────
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 8, bottom: 4),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.sceneGray.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // ── Header ──────────────────────────────────────────
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.dramaticCrimson
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${scene.index + 1}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.dramaticCrimson,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Generate ${scene.title ?? "Scene ${scene.index + 1}"}',
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            Text(
                              _formatDuration(durationSec),
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(
                                      color: AppColors.stageGold,
                                      fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$lineCount ${lineCount == 1 ? "line" : "lines"}',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(color: AppColors.sceneGray),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // ── Content ─────────────────────────────────────────
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // ── Cost Preview ──────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.dramaticCrimson
                          .withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.dramaticCrimson
                            .withValues(alpha: 0.1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.monetization_on_outlined,
                                size: 18, color: AppColors.stageGold),
                            const SizedBox(width: 8),
                            Text(
                              'Cost Estimate',
                              style: theme.textTheme.labelLarge
                                  ?.copyWith(
                                      fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _costRow(theme, 'Scene image (Stage 1)',
                            '0.2 credits'),
                        const SizedBox(height: 6),
                        _costRow(theme, 'Video generation (Stage 2)',
                            '0.5 credits'),
                        const SizedBox(height: 6),
                        _costRow(theme, 'Continuity + processing',
                            '0.3 credits'),
                        const Divider(height: 16),
                        _costRow(theme, 'Total estimated',
                            '1 credit',
                            bold: true),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Generate Button ───────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Generation will be available in '
                              'a future update.',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.auto_awesome, size: 20),
                      label: const Text('Start Generation'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.dramaticCrimson,
                        foregroundColor: Colors.white,
                        textStyle:
                            theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),

                  // ── Generation progress placeholder ───────────
                  // TODO (Slice 1.11): Replace with live progress.
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.sceneGray
                          .withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.hourglass_empty,
                            size: 20,
                            color: AppColors.sceneGray
                                .withValues(alpha: 0.4)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Generation progress will appear here '
                            'once the pipeline is connected.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.sceneGray,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Export section ────────────────────────────
                  const Divider(),
                  const SizedBox(height: 16),
                  Text(
                    'Ready to share?',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Export your story once all scenes are approved.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.sceneGray),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Export will be available in '
                              'a future update.',
                            ),
                          ),
                        );
                      },
                      icon:
                          const Icon(Icons.ios_share, size: 18),
                      label: const Text('Export Story'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _costRow(ThemeData theme, String label, String value,
      {bool bold = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: (bold
                    ? theme.textTheme.bodyMedium
                    : theme.textTheme.bodySmall)
                ?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          value,
          style: (bold
                  ? theme.textTheme.labelMedium
                  : theme.textTheme.labelSmall)
              ?.copyWith(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: bold ? AppColors.dramaticCrimson : AppColors.sceneGray,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Scene Form Modal — bottom sheet for creating/editing a scene
// ═══════════════════════════════════════════════════════════════════════

/// Bottom modal for creating a new scene or editing an existing one.
class _SceneFormModal extends StatefulWidget {
  const _SceneFormModal({
    required this.storyId,
    this.scene,
    required this.characters,
    required this.onSaved,
  });

  final String storyId;
  final scene_model.Scene? scene;
  final List<Character> characters;
  final VoidCallback onSaved;

  bool get isEditing => scene != null;

  @override
  State<_SceneFormModal> createState() => _SceneFormModalState();
}

class _SceneFormModalState extends State<_SceneFormModal> {
  final _titleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _timeCtrl = TextEditingController();
  final _moodCtrl = TextEditingController();
  final _transInCtrl = TextEditingController();
  final _transOutCtrl = TextEditingController();
  final _actionsCtrl = TextEditingController();

  List<String> _selectedCharIds = [];
  var _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.scene;
    if (s != null) {
      _titleCtrl.text = s.title ?? '';
      _locationCtrl.text = (s.setting['location'] as String?) ?? '';
      _timeCtrl.text = (s.setting['time'] as String?) ?? '';
      _moodCtrl.text = s.mood ?? '';
      _transInCtrl.text = s.transitionIn ?? '';
      _transOutCtrl.text = s.transitionOut ?? '';
      _selectedCharIds = List<String>.from(s.charactersPresent);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _timeCtrl.dispose();
    _moodCtrl.dispose();
    _transInCtrl.dispose();
    _transOutCtrl.dispose();
    _actionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Title is required.');
      return;
    }

    final setting = <String, String>{};
    final loc = _locationCtrl.text.trim();
    final time = _timeCtrl.text.trim();
    if (loc.isNotEmpty) setting['location'] = loc;
    if (time.isNotEmpty) setting['time'] = time;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final repo = context.read<SceneRepository>();

      if (widget.isEditing) {
        await repo.updateScene(
          widget.scene!.sceneId,
          title: title,
          setting: setting.isNotEmpty ? setting : null,
          mood: _moodCtrl.text.trim().isNotEmpty
              ? _moodCtrl.text.trim()
              : null,
          charactersPresent: _selectedCharIds,
          transitionIn: _transInCtrl.text.trim().isNotEmpty
              ? _transInCtrl.text.trim()
              : null,
          transitionOut: _transOutCtrl.text.trim().isNotEmpty
              ? _transOutCtrl.text.trim()
              : null,
          actions: _actionsCtrl.text.trim().isNotEmpty
              ? [_actionsCtrl.text.trim()]
              : null,
        );
      } else {
        await repo.createScene(
          storyId: widget.storyId,
          title: title,
          setting: setting.isNotEmpty ? setting : null,
          mood: _moodCtrl.text.trim().isNotEmpty
              ? _moodCtrl.text.trim()
              : null,
          charactersPresent:
              _selectedCharIds.isNotEmpty ? _selectedCharIds : null,
          transitionIn: _transInCtrl.text.trim().isNotEmpty
              ? _transInCtrl.text.trim()
              : null,
          transitionOut: _transOutCtrl.text.trim().isNotEmpty
              ? _transOutCtrl.text.trim()
              : null,
          actions: _actionsCtrl.text.trim().isNotEmpty
              ? [_actionsCtrl.text.trim()]
              : null,
        );
      }

      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.isEditing ? 'Edit Scene' : 'Add Scene';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 8, bottom: 4),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.sceneGray.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(label,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Scene Title',
                      hintText: 'e.g. The Confrontation',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _locationCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      hintText: 'e.g. A dimly lit café',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _timeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Time of Day',
                      hintText: 'e.g. Late evening',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _moodCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mood',
                      hintText: 'e.g. Tense, Romantic',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 16),
                  Text('Characters Present',
                      style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  if (widget.characters.isEmpty)
                    Text('No characters in this story yet.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.sceneGray,
                          fontStyle: FontStyle.italic,
                        ))
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: widget.characters.map((ch) {
                        final selected =
                            _selectedCharIds.contains(ch.characterId);
                        return FilterChip(
                          label: Text(ch.name),
                          selected: selected,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _selectedCharIds.add(ch.characterId);
                              } else {
                                _selectedCharIds.remove(ch.characterId);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _transInCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Transition In',
                      hintText: 'e.g. Cut, Fade from black',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _transOutCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Transition Out',
                      hintText: 'e.g. Fade to black',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _actionsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Direction Notes',
                      hintText: 'e.g. Marcus enters, slams door',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                    textInputAction: TextInputAction.newline,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: const TextStyle(
                            color: AppColors.errorRed, fontSize: 13),
                        textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(_saving
                          ? 'Saving...'
                          : widget.isEditing
                              ? 'Save Changes'
                              : 'Add Scene'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
