/// Dialogue Editor screen — Wizard Step 4 of 5.
///
/// Write dialogue scripts per scene — speaker-assigned lines with emotional
/// annotations and pacing controls. This is the product's creative centerpiece.
///
/// See docs/Dramatix/screens.md#9-dialogue-editor-wizard-step-4 for spec.
/// See docs/Dramatix/features.md#f-005-dialogue-editor for acceptance criteria.
library;

import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/scene.dart' as scene_model;
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';
import 'package:dramatix/core/widgets/dialogue_line.dart';

/// Average speaking rate: ~2.85 words per second (171 wpm TTS avg).
const double _secondsPerWord = 0.35;

/// Minimum seconds per line (a beat between lines).
const double _minSecondsPerLine = 1.0;

/// Mutable state for a single dialogue line during editing.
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

  /// Unique key for identifying this line during reordering.
  final UniqueKey key = UniqueKey();

  /// Convert to a JSON-serializable map for the API.
  Map<String, dynamic> toJson() => {
        'speaker_id': speakerId,
        'line_text': lineText,
        'emotion': emotion,
        'pause_before_ms': pauseBeforeMs,
        'pause_after_ms': pauseAfterMs,
        'intensity': intensity,
      };

  /// Create from a DialogueLine model.
  factory _LineState.fromDialogueLine(scene_model.DialogueLine dl) => _LineState(
        speakerId: dl.speakerId,
        lineText: dl.lineText,
        emotion: dl.emotion,
        pauseBeforeMs: dl.pauseBeforeMs,
        pauseAfterMs: dl.pauseAfterMs,
        intensity: dl.intensity,
      );
}

/// Estimate total scene duration from dialogue lines.
///
/// Formula: ceil(total_words × seconds_per_word + total_pause_ms / 1000)
/// with a per-line minimum floor.
int estimateDialogueDuration(List<_LineState> lines) {
  if (lines.isEmpty) return 0;

  double totalWords = 0;
  double totalPauseSec = 0;

  for (final line in lines) {
    final wordCount =
        line.lineText.trim().isNotEmpty ? line.lineText.trim().split(RegExp(r'\s+')).length : 0;
    totalWords += wordCount;
    totalPauseSec += (line.pauseBeforeMs + line.pauseAfterMs) / 1000.0;
  }

  final speakingSec = totalWords * _secondsPerWord;
  final rawSec = speakingSec + totalPauseSec;
  final minSec = lines.length * _minSecondsPerLine;

  final effectiveSec = max(rawSec, minSec);
  return effectiveSec.ceil().clamp(1, 999999);
}

/// Dialogue Editor — wizard step 4.
class DialogueEditorScreen extends StatefulWidget {
  const DialogueEditorScreen({super.key, required this.storyId});

  final String storyId;

  @override
  State<DialogueEditorScreen> createState() => _DialogueEditorScreenState();
}

class _DialogueEditorScreenState extends State<DialogueEditorScreen> {
  // ── Data ──────────────────────────────────────────────────────
  var _isLoading = true;
  var _isSaving = false;
  String? _errorMessage;

  /// All scenes for this story (loaded from API).
  List<scene_model.Scene> _scenes = [];

  /// Characters in the story, keyed by character ID.
  Map<String, Character> _characters = {};

  /// Index of the currently active scene tab.
  int _currentSceneIndex = 0;

  /// Per-scene editable dialogue line states.
  final Map<String, List<_LineState>> _dialogueStates = {};

  /// Per-scene snapshot of the last saved dialogue (for dirty tracking).
  final Map<String, String?> _lastSavedHashes = {};

  /// Key of the line currently previewing voice (if any).
  String? _previewPlayingKey;

  // ── Lifecycle ─────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
            final sceneRepo = context.read<SceneRepository>();

      // Load scenes and characters in parallel.
      final scenes = await sceneRepo.listScenes(widget.storyId);
      final characters =
          await context.read<CharacterRepository>().listByStory(widget.storyId);

      // Build character lookup.
      final charMap = <String, Character>{};
      for (final c in characters) {
        charMap[c.characterId] = c;
      }

      // Initialize dialogue states from loaded data.
      final dialogueStates = <String, List<_LineState>>{};
      final savedHashes = <String, String?>{};

      for (final scene in scenes) {
        final lines = scene.dialogueScript
            .map((dl) => _LineState.fromDialogueLine(dl))
            .toList();
        dialogueStates[scene.sceneId] = lines;
        savedHashes[scene.sceneId] = _hashLines(lines);
      }

      if (!mounted) return;
      setState(() {
        _scenes = scenes;
        _characters = charMap;
        _dialogueStates
          ..clear()
          ..addAll(dialogueStates);
        _lastSavedHashes
          ..clear()
          ..addAll(savedHashes);
        _isLoading = false;
        // Ensure current index is valid.
        if (_currentSceneIndex >= _scenes.length && _scenes.isNotEmpty) {
          _currentSceneIndex = 0;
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

  // ── Helpers ───────────────────────────────────────────────────

  /// The currently active scene, or null if none loaded.
  scene_model.Scene? get _currentScene =>
      _scenes.isNotEmpty && _currentSceneIndex < _scenes.length
          ? _scenes[_currentSceneIndex]
          : null;

  /// The dialogue lines for the current scene.
  List<_LineState> get _currentLines {
    final scene = _currentScene;
    if (scene == null) return [];
    return _dialogueStates[scene.sceneId] ?? [];
  }

  /// Characters present in the current scene.
  List<Character> get _currentSceneChars {
    final scene = _currentScene;
    if (scene == null) return [];
    return scene.charactersPresent
        .map((id) => _characters[id])
        .whereType<Character>()
        .toList();
  }

  /// Compute a stable hash of the current dialogue state.
  String _hashLines(List<_LineState> lines) {
    final buffer = StringBuffer();
    for (final l in lines) {
      buffer.write(
        '${l.speakerId}|${l.lineText}|${l.emotion}|${l.pauseBeforeMs}|${l.pauseAfterMs}',
      );
    }
    return buffer.toString();
  }

  /// Whether the current scene has unsaved changes.
  bool get _hasUnsavedChanges {
    final scene = _currentScene;
    if (scene == null) return false;
    final current = _hashLines(_currentLines);
    final saved = _lastSavedHashes[scene.sceneId];
    return current != saved;
  }

  /// Determine the primary speaker from the dialogue lines.
  /// Returns the character ID with the most line_text, or null if empty.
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

  /// Create the character-quick-switch callback for a given speaker ID.
  /// Tapping a character avatar sets them as the speaker for the next
  /// new blank line.
  void _quickSwitch(String characterId) {
    // Find the last line with an empty text — set its speaker.
    final lines = _currentLines;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (lines[i].lineText.isEmpty) {
        setState(() => lines[i].speakerId = characterId);
        return;
      }
    }
    // No empty line — create one.
    _addLine(speakerId: characterId);
  }

  // ── Line CRUD ─────────────────────────────────────────────────

  void _addLine({String speakerId = '', String emotion = 'neutral'}) {
    final scene = _currentScene;
    if (scene == null) return;

    setState(() {
      _dialogueStates[scene.sceneId]!.add(_LineState(
        speakerId: speakerId,
        lineText: '',
        emotion: emotion,
      ),);
    });
  }

  void _deleteLine(int index) {
    final scene = _currentScene;
    if (scene == null) return;

    setState(() {
      _dialogueStates[scene.sceneId]!.removeAt(index);
    });
  }

  void _onReorder(int oldIndex, int newIndex) {
    final scene = _currentScene;
    if (scene == null) return;

    setState(() {
      // Adjust for ReorderableListView's behavior when moving down.
      if (oldIndex < newIndex) newIndex -= 1;
      final lines = _dialogueStates[scene.sceneId]!;
      final item = lines.removeAt(oldIndex);
      lines.insert(newIndex, item);
    });
  }

  // ── Save Dialogue ─────────────────────────────────────────────

  Future<void> _saveDialogue() async {
    final scene = _currentScene;
    if (scene == null || _isSaving) return;

    setState(() => _isSaving = true);

    try {
      final service = context.read<SceneRepository>();
      final lines = _currentLines;
      final duration = estimateDialogueDuration(lines);
      final primarySpeaker = _detectPrimarySpeaker(lines);

      await service.saveDialogue(
        scene.sceneId,
        dialogueScript: lines.map((l) => l.toJson()).toList(),
        estimatedDurationSec: duration,
        primarySpeaker: primarySpeaker,
      );

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _lastSavedHashes[scene.sceneId] = _hashLines(lines);

        // Update the scene model with the new duration.
        final idx = _scenes.indexWhere((s) => s.sceneId == scene.sceneId);
        if (idx >= 0) {
          _scenes[idx] = _scenes[idx].copyWith(
            dialogueScript: lines
                .map((l) => scene_model.DialogueLine.fromJson(l.toJson()))
                .toList(),
            estimatedDurationSec: duration,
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
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save: $e')),
      );
    }
  }

  // ── Voice Preview ─────────────────────────────────────────────

  Future<void> _voicePreview(int lineIndex) async {
    final scene = _currentScene;
    if (scene == null) return;

    final lines = _currentLines;
    if (lineIndex < 0 || lineIndex >= lines.length) return;

    final line = lines[lineIndex];
    setState(() => _previewPlayingKey = line.key.toString());

    try {
      final service = context.read<SceneRepository>();
      await service.voicePreview(
        scene.sceneId,
        lineText: line.lineText,
        speakerId: line.speakerId,
        emotion: line.emotion,
      );

      // Stub: TTS provider not yet integrated.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Voice preview is coming soon. '
              'TTS integration is planned for a future update.',
            ),
          ),
        );
      }
    } catch (_) {
      // Ignore — stub endpoint may fail.
    } finally {
      if (mounted) setState(() => _previewPlayingKey = null);
    }
  }

  // ── Scene Switching ───────────────────────────────────────────

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text(
          'You have unsaved changes to the dialogue. '
          'Discard them?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _switchScene(int index) {
    if (index == _currentSceneIndex) return;
    if (_hasUnsavedChanges) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unsaved Changes'),
          content: const Text('Save before switching scenes?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop(true);
                _saveDialogue().then((_) {
                  setState(() => _currentSceneIndex = index);
                });
              },
              child: const Text('Save & Switch'),
            ),
          ],
        ),
      );
    } else {
      setState(() => _currentSceneIndex = index);
    }
  }

  // ── Navigation ────────────────────────────────────────────────

  Future<void> _goBack() async {
    final canPop = await _onWillPop();
    if (canPop && mounted) context.pop();
  }

  void _goNext() {
    if (_hasUnsavedChanges) {
      _saveDialogue().then((_) {
        if (mounted) {
          context.pushNamed('storyReview',
              pathParameters: {'storyId': widget.storyId},);
        }
      });
    } else {
      context.pushNamed('storyReview',
          pathParameters: {'storyId': widget.storyId},);
    }
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final canPop = await _onWillPop();
        if (canPop && mounted) context.pop();
      },
      child: Scaffold(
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

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    return AppBar(
      title: const Text('Dialogue Editor'),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: _goBack,
        tooltip: 'Back to Scene Planner',
      ),
      actions: [
        // Prompt Wizard — preview generated prompts for current scene
        IconButton(
          icon: const Icon(Icons.auto_awesome, size: 20),
          tooltip: 'Prompt Wizard',
          onPressed: () {
            final scene = _currentScene;
            if (scene != null) {
              context.pushNamed(
                'promptWizard',
                pathParameters: {
                  'storyId': widget.storyId,
                  'sceneId': scene.sceneId,
                },
              );
            }
          },
        ),
        // Save button with dirty indicator
        if (_hasUnsavedChanges)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.stageGold,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        IconButton(
          icon: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          tooltip: 'Save dialogue',
          onPressed: _isSaving ? null : _saveDialogue,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildErrorState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline,
                size: 48,
                color: theme.colorScheme.error.withValues(alpha: 0.5),),
            const SizedBox(height: 16),
            Text('Something went wrong',
                style: theme.textTheme.titleMedium,),
            const SizedBox(height: 8),
            Text(_errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.sceneGray,
                ),),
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

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_outlined,
                size: 64,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),),
            const SizedBox(height: 16),
            Text('No Scenes Yet',
                style: theme.textTheme.headlineSmall,),
            const SizedBox(height: 8),
            Text(
              'Plan your scenes in the Scene Planner before\n'
              'writing dialogue.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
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

  Widget _buildBody(ThemeData theme) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Wizard Progress Indicator ──────────────────────────
          _buildWizardProgress(theme),

          const SizedBox(height: 12),

          // ── Scene Tab Selector ─────────────────────────────────
          _buildSceneTabs(theme),

          const SizedBox(height: 4),

          // ── Character Quick-Switch Bar ─────────────────────────
          _buildQuickSwitchBar(theme),

          const SizedBox(height: 8),

          // ── Scene context info ─────────────────────────────────
          _buildSceneContext(theme),

          // ── Dialogue Script Area ───────────────────────────────
          Expanded(child: _buildDialogueArea(theme)),

          // ── Bottom Bar: Add Line + Duration + Nav ──────────────
          _buildBottomBar(theme),
        ],
      ),
    );
  }

  Widget _buildWizardProgress(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final isCurrent = i == 3; // Step 4 of 5 (0-indexed)
              final isPast = i < 3;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? AppColors.stageGold
                        : isPast
                            ? AppColors.stageGold.withValues(alpha: 0.6)
                            : theme.colorScheme.outline
                                .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 4),
          Text(
            'Step 4 of 5 — Write Your Script',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSceneTabs(ThemeData theme) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _scenes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final scene = _scenes[index];
          final isActive = index == _currentSceneIndex;
          final hasLines =
              (_dialogueStates[scene.sceneId]?.length ?? 0) > 0;

          return GestureDetector(
            onTap: () => _switchScene(index),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isActive
                    ? AppColors.stageGold.withValues(alpha: 0.15)
                    : theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isActive
                      ? AppColors.stageGold
                      : theme.colorScheme.outline.withValues(alpha: 0.2),
                  width: isActive ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'S${index + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight:
                          isActive ? FontWeight.bold : FontWeight.normal,
                      color: isActive
                          ? AppColors.stageGold
                          : theme.colorScheme.onSurface
                              .withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    scene.title ?? 'Scene ${index + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  if (hasLines) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.menu_book,
                        size: 12,
                        color: isActive
                            ? AppColors.stageGold
                            : AppColors.sceneGray,),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickSwitchBar(ThemeData theme) {
    final chars = _currentSceneChars;
    if (chars.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: chars.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final ch = chars[index];
          return GestureDetector(
            onTap: () => _quickSwitch(ch.characterId),
            child: Tooltip(
              message: 'Set $ch as next speaker',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.1),
                    child: Text(
                      ch.name.isNotEmpty
                          ? ch.name[0].toUpperCase()
                          : '?',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ch.name.length > 8
                        ? '${ch.name.substring(0, 7)}…'
                        : ch.name,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: AppColors.sceneGray,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSceneContext(ThemeData theme) {
    final scene = _currentScene;
    if (scene == null) return const SizedBox.shrink();

    final duration = _currentDurationSec;
    final lineCount = _currentLines.length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          if (scene.settingSummary.isNotEmpty) ...[
            const Icon(Icons.location_on_outlined,
                size: 14, color: AppColors.sceneGray,),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                scene.settingSummary,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.sceneGray,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
          ],
          const Icon(Icons.people_outline, size: 14, color: AppColors.sceneGray),
          const SizedBox(width: 4),
          Text(
            '${_currentSceneChars.length}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.sceneGray,
            ),
          ),
          const Spacer(),
          Text(
            '$lineCount ${lineCount == 1 ? "line" : "lines"}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.sceneGray,
            ),
          ),
          if (duration > 0) ...[
            const SizedBox(width: 12),
            const Icon(Icons.timer_outlined, size: 14, color: AppColors.stageGold),
            const SizedBox(width: 4),
            Text(
              _formatDuration(duration),
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.stageGold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Live-computed duration for the current scene.
  int get _currentDurationSec => estimateDialogueDuration(_currentLines);

  Widget _buildDialogueArea(ThemeData theme) {
    final chars = _currentSceneChars;
    final scene = _currentScene;

    // Establishing shot (0 characters) — no dialogue needed.
    if (chars.isEmpty && scene != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.landscape, size: 48,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),),
            const SizedBox(height: 12),
            Text('Establishing Shot',
                style: theme.textTheme.titleMedium,),
            const SizedBox(height: 4),
            Text(
              'No characters in this scene.\nNo dialogue is needed.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.sceneGray,
              ),
            ),
          ],
        ),
      );
    }

    final lines = _currentLines;
    if (lines.isEmpty && scene != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline,
                size: 48,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),),
            const SizedBox(height: 12),
            Text('Write the first line.',
                style: theme.textTheme.titleMedium,),
            const SizedBox(height: 4),
            Text(
              'Who\'s speaking?',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.sceneGray,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _addLine,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add First Line'),
            ),
          ],
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: lines.length,
      onReorder: _onReorder,
      buildDefaultDragHandles: true,
      itemBuilder: (context, index) {
        final line = lines[index];
        return DialogueLineWidget(
          key: line.key,
          availableCharacters: chars,
          speakerId: line.speakerId,
          lineText: line.lineText,
          emotion: line.emotion,
          pauseBeforeMs: line.pauseBeforeMs,
          pauseAfterMs: line.pauseAfterMs,
          index: index,
          onSpeakerChanged: (v) => setState(() => line.speakerId = v),
          onTextChanged: (v) => setState(() => line.lineText = v),
          onEmotionChanged: (v) => setState(() => line.emotion = v),
          onPauseBeforeChanged: (v) =>
              setState(() => line.pauseBeforeMs = v),
          onPauseAfterChanged: (v) =>
              setState(() => line.pauseAfterMs = v),
          onDelete: () => _deleteLine(index),
          onPreviewVoice: () => _voicePreview(index),
          isPreviewPlaying: _previewPlayingKey == line.key.toString(),
        );
      },
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final duration = _currentDurationSec;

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
            // ── Duration estimate ────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.timer_outlined, size: 16,
                    color: AppColors.stageGold,),
                const SizedBox(width: 6),
                Text(
                  'Estimated duration: ${_formatDuration(duration)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.stageGold,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (duration > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    '(${_currentLines.length} ${_currentLines.length == 1 ? "line" : "lines"})',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.sceneGray,
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 8),

            // ── Action Buttons: Add Line + Back/Next ─────────────
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                // Add Line
                OutlinedButton.icon(
                  onPressed: () => _addLine(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Line'),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),

                // Back + Next grouped
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Back
                    OutlinedButton.icon(
                      onPressed: _goBack,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Back'),
                    ),
                    const SizedBox(width: 8),

                    // Next
                    FilledButton.icon(
                      onPressed: _goNext,
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: const Text('Next: Review & Launch'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Format a duration in seconds as a human-readable string.
  static String _formatDuration(int totalSec) {
    if (totalSec <= 0) return '--';
    final min = totalSec ~/ 60;
    final sec = totalSec % 60;
    if (min > 0) return '${min}m ${sec}s';
    return '${sec}s';
  }
}
