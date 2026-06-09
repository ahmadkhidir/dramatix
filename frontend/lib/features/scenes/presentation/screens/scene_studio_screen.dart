/// Scene Studio — Wizard Step 4 of 4.
///
/// The central creative workspace where each scene is built, generated,
/// and reviewed — all in one view. The main canvas shows only the
/// active scene's dialogue editor. Swipe left/right to navigate between
/// scenes. Scene list, character picker, and scene details live in an
/// end drawer accessible via the AppBar info button.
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

/// Wizard step labels.
const List<String> _wizardLabels = [
  'Story Setup',
  'Cast Characters',
  'Scene Outline',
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
  const SceneStudioScreen({super.key, required this.storyId});
  final String storyId;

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

  void _editOutline() {
    void navigate() {
      context.pushNamed('scenePlanner',
          pathParameters: {'storyId': widget.storyId});
    }

    if (_hasUnsavedChanges) {
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unsaved Changes'),
          content:
              const Text('Save your dialogue before editing the outline?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx, true);
                navigate();
              },
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _saveDialogue().then((_) {
                  if (mounted) navigate();
                });
              },
              child: const Text('Save & Edit'),
            ),
          ],
        ),
      );
    } else {
      navigate();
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
          currentStep: 4,
          totalSteps: 4,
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
      width: MediaQuery.of(context).size.width * 0.78,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ──────────────────────────────────────────
            _drawerHeader(theme, active),

            // ── Content ─────────────────────────────────────────
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Scenes ───────────────────────────────────
                  _drawerSectionLabel(theme, 'Scenes',
                      Icons.list_alt, '${_scenes.length} total'),
                  const SizedBox(height: 8),
                  ..._scenes.asMap().entries.map((e) {
                    final idx = e.key;
                    final sc = e.value;
                    final isActive = idx == _currentIndex;
                    final hasDialogue =
                        (_dialogueStates[sc.sceneId]?.isNotEmpty ?? false);
                    return _drawerSceneRow(
                        theme, sc, idx, isActive, hasDialogue);
                  }),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      _scaffoldKey.currentState?.closeEndDrawer();
                      _editOutline();
                    },
                    icon:
                        const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Outline'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 40),
                    ),
                  ),

                  const Divider(height: 32),

                  // ── Characters ───────────────────────────────
                  _drawerSectionLabel(theme,
                      'Characters', Icons.people_outline,
                      '${chars.length} in scene'),
                  const SizedBox(height: 8),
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

                  const Divider(height: 32),

                  // ── Scene Details ────────────────────────────
                  _drawerSectionLabel(theme,
                      'Scene Details', Icons.info_outline),
                  const SizedBox(height: 8),
                  _drawerInfoRow(theme, Icons.place_outlined, 'Setting',
                      active.settingSummary.isNotEmpty
                          ? active.settingSummary
                          : 'None'),
                  const SizedBox(height: 6),
                  _drawerInfoRow(
                      theme,
                      Icons.mood,
                      'Mood',
                      active.mood != null && active.mood!.isNotEmpty
                          ? active.mood!
                          : 'None'),
                  if (active.transitionIn != null &&
                      active.transitionIn!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _drawerInfoRow(theme, Icons.play_arrow, 'Transition In',
                        active.transitionIn!),
                  ],
                  if (active.transitionOut != null &&
                      active.transitionOut!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _drawerInfoRow(theme, Icons.stop, 'Transition Out',
                        active.transitionOut!),
                  ],
                  const SizedBox(height: 6),
                  _drawerInfoRow(theme, Icons.timer_outlined, 'Duration',
                      _formatDuration(duration)),
                  const SizedBox(height: 6),
                  _drawerInfoRow(theme, Icons.menu_book, 'Lines',
                      '$lineCount ${lineCount == 1 ? "line" : "lines"}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
  Widget _drawerSceneRow(ThemeData theme, scene_model.Scene sc,
      int idx, bool isActive, bool hasDialogue) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: isActive
            ? AppColors.dramaticCrimson.withValues(alpha: 0.06)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            _scaffoldKey.currentState?.closeEndDrawer();
            _goToScene(idx);
          },
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.dramaticCrimson
                        : AppColors.sceneGray.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${sc.index + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isActive ? Colors.white : AppColors.sceneGray,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sc.title ?? 'Scene ${sc.index + 1}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: isActive
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (sc.settingSummary.isNotEmpty)
                        Text(
                          sc.settingSummary,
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
                if (hasDialogue)
                  Icon(Icons.menu_book,
                      size: 14, color: AppColors.stageGold),
                if (isActive)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(Icons.check_circle,
                        size: 16, color: AppColors.dramaticCrimson),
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

  /// An info row in the drawer (icon + label + value).
  Widget _drawerInfoRow(
      ThemeData theme, IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: AppColors.sceneGray),
        const SizedBox(width: 8),
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.sceneGray),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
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
