/// Generate Modal — bottom sheet for per-scene generation controls.
///
/// Displayed when the user taps "Generate Scene" in Scene Studio.
/// Swipe left/right to navigate between scenes. Each scene page
/// shows either:
///   - Setup: cost estimate + Start Generation button
///   - Generating: live progress for this scene only
///   - Complete: thumbnail + status for this scene
///
/// Generation is launched ONE SCENE AT A TIME. Each scene page's
/// button generates only that scene via the per-scene endpoint.
///
/// See docs/Dramatix/screens.md#9-scene-studio--per-scene-builder for spec.
/// See docs/Dramatix/features.md F-005 for per-scene generation design.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/scene.dart' show Scene;
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/auth/data/repositories/auth_repository.dart';
import 'package:dramatix/features/generation/data/repositories/generation_repository.dart';
import 'package:dramatix/features/generation/presentation/widgets/segment_status_badge.dart';
import 'package:dramatix/features/scenes/presentation/widgets/dialogue_helpers.dart'
    show formatDuration;

/// Holds the result of a completed scene generation.
class _SceneGenerationResult {
  final String segmentId;
  final String status;
  final String? thumbnailUrl;
  final String? imageUrl;

  const _SceneGenerationResult({
    required this.segmentId,
    required this.status,
    this.thumbnailUrl,
    this.imageUrl,
  });

  bool get isComplete =>
      status == 'stage1_completed' ||
      status == 'stage2_running' ||
      status == 'completed';

  bool get isFailed => status == 'failed';
}

/// Bottom modal sheet for per-scene generation.
class GenerateModal extends StatefulWidget {
  const GenerateModal({
    super.key,
    required this.scenes,
    required this.initialIndex,
    required this.dialogueLineCounts,
  });

  /// All scenes in the story, in order.
  final List<Scene> scenes;

  /// Index of the scene to show first.
  final int initialIndex;

  /// Map from scene ID to line count for the duration estimate row.
  final Map<String, int> dialogueLineCounts;

  @override
  State<GenerateModal> createState() => _GenerateModalState();
}

class _GenerateModalState extends State<GenerateModal> {
  late int _currentIndex;
  late final PageController _pageController;
  late final GenerationRepository _generationRepo;

  // ── Per-scene generation tracking ──────────────────────────────
  /// Index of the scene currently being generated, or null if idle.
  int? _generatingSceneIndex;

  /// Whether the generation API call is in progress for the current scene.
  bool _isStarting = false;

  /// Per-scene results map: scene index → result data (once complete).
  final Map<int, _SceneGenerationResult> _sceneResults = {};

  /// Error message for the current scene page.
  String? _errorMessage;

  /// Live progress from the API — used to extract per-scene segment data.
  GenerationProgress? _progress;
  Timer? _pollTimer;

  // Derived flags for header action buttons
  bool get _allScenesHaveVideo {
    if (widget.scenes.isEmpty) return false;
    return widget.scenes.every((sc) {
      final result = _sceneResults[sc.index];
      return result != null && result.status == 'completed';
    });
  }

  bool get _allScenesMerged => _allScenesHaveVideo;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);

    final authRepo = AuthRepository();
    _generationRepo = GenerationRepository(
      apiClient: ApiClient(authRepository: authRepo),
    );

    // Load any already-generated segments so the reopen state shows
    // previous thumbnails instead of a fresh setup page.
    _loadExistingProgress();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  /// Fetch current generation progress and pre-populate [_sceneResults]
  /// with any segments that have already completed Stage 1. This ensures
  /// that when the modal reopens, previously generated scenes show their
  /// thumbnail and status rather than a fresh "Start Generation" button.
  Future<void> _loadExistingProgress() async {
    if (_storyId.isEmpty) return;
    try {
      final progress = await _generationRepo.getProgress(_storyId);
      if (!mounted) return;
      setState(() {
        _progress = progress;
        for (final seg in progress.segments) {
          if (seg.status == 'stage1_completed' ||
              seg.status == 'stage2_running' ||
              seg.status == 'completed' ||
              seg.status == 'failed') {
            _sceneResults[seg.index] = _SceneGenerationResult(
              segmentId: seg.segmentId,
              status: seg.status,
              thumbnailUrl: seg.thumbnailUrl,
              imageUrl: seg.imageUrl,
            );
          }
        }
      });
    } catch (_) {
      // Silently ignore — the modal falls back to setup pages.
    }
  }

  // ── Computed ──────────────────────────────────────────────────────

  Scene get _currentScene => widget.scenes[_currentIndex];

  int get _currentDurationSec => _currentScene.estimatedDurationSec ?? 0;

  int get _currentLineCount =>
      widget.dialogueLineCounts[_currentScene.sceneId] ?? 0;

  bool get _canGoNext => _currentIndex < widget.scenes.length - 1;
  bool get _canGoPrev => _currentIndex > 0;

  String get _storyId =>
      widget.scenes.isNotEmpty ? widget.scenes.first.storyId : '';

  // ── Per-scene helpers ──────────────────────────────────────────────

  /// Whether the given scene index is currently being generated.
  bool _isSceneGenerating(int index) => _generatingSceneIndex == index;

  /// Whether the given scene index has completed Stage 1.
  bool _isSceneComplete(int index) {
    final result = _sceneResults[index];
    return result != null && result.isComplete;
  }

  /// Get the live segment progress for a specific scene from the API
  /// poll data.
  SegmentProgress? _getSegmentForScene(int sceneIndex) {
    if (_progress == null) return null;
    // The segment index matches the scene index (1:1 mapping).
    try {
      return _progress!.segments.firstWhere(
        (s) => s.index == sceneIndex,
      );
    } catch (_) {
      return null;
    }
  }

  // ── Generation actions ────────────────────────────────────────────

  Future<void> _startGenerationForScene(int sceneIndex) async {
    final scene = widget.scenes[sceneIndex];
    if (_storyId.isEmpty) return;

    // Don't start if already generating this scene or another scene
    if (_generatingSceneIndex != null) return;

    setState(() {
      _isStarting = true;
      _errorMessage = null;
      _generatingSceneIndex = sceneIndex;
    });

    try {
      await _generationRepo.startSceneGeneration(scene.sceneId);
      setState(() => _isStarting = false);
      await _fetchProgressForScene(sceneIndex);
      _startPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isStarting = false;
        _generatingSceneIndex = null;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _fetchProgressForScene(int sceneIndex) async {
    if (_storyId.isEmpty) return;
    try {
      final progress = await _generationRepo.getProgress(_storyId);
      if (!mounted) return;

      // Find the segment for the scene being generated
      final segment = _getSegmentForScene(sceneIndex);

      setState(() {
        _progress = progress;
      });

      // Check if this scene's segment has resolved
      if (segment != null) {
        final isDone = segment.status == 'stage1_completed' ||
            segment.status == 'completed' ||
            segment.status == 'failed';

        if (isDone && _generatingSceneIndex == sceneIndex) {
          // Store the result
          _sceneResults[sceneIndex] = _SceneGenerationResult(
            segmentId: segment.segmentId,
            status: segment.status,
            thumbnailUrl: segment.thumbnailUrl,
            imageUrl: segment.imageUrl,
          );
          _generatingSceneIndex = null;
          _pollTimer?.cancel();
        }
      }
    } catch (_) {
      // Silently retry on next poll
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_generatingSceneIndex != null) {
        _fetchProgressForScene(_generatingSceneIndex!);
      }
    });
  }

  void _regenerateScene(Scene scene) {
    // Clear existing result and re-generate
    _sceneResults.remove(scene.index);
    _startGenerationForScene(scene.index);
  }

  Future<void> _cancelGeneration() async {
    if (_storyId.isEmpty) return;
    try {
      await _generationRepo.cancelGeneration(_storyId);
      _pollTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _generatingSceneIndex = null;
        _isStarting = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to cancel: $e')),
      );
    }
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.70,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Fixed header ─────────────────────────────────────
            _buildDragHandle(),
            _buildSceneHeaderRow(theme),
            const Divider(height: 1),
            _buildActionButtonRow(theme),
            const Divider(height: 1),

            // ── Swipeable scene pages ────────────────────────────
            // Each page dynamically shows setup, generating, or
            // complete state for that scene.
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.scenes.length,
                onPageChanged: (i) => setState(() => _currentIndex = i),
                itemBuilder: (context, i) {
                  final sc = widget.scenes[i];
                  final durSec = sc.estimatedDurationSec ?? 0;
                  final lines = widget.dialogueLineCounts[sc.sceneId] ?? 0;

                  if (_isSceneGenerating(i)) {
                    return _buildGeneratingPage(theme, sc, durSec, lines);
                  }
                  if (_isSceneComplete(i)) {
                    return _buildCompletePage(
                      theme,
                      sc,
                      durSec,
                      lines,
                      _sceneResults[i]!,
                    );
                  }
                  return _buildSetupPage(theme, sc, durSec, lines);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Drag handle ──────────────────────────────────────────────────

  Widget _buildDragHandle() {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 8, bottom: 4),
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.sceneGray.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  // ── Scene header row ─────────────────────────────────────────────

  Widget _buildSceneHeaderRow(ThemeData theme) {
    final sc = _currentScene;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          // Scene number badge
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.dramaticCrimson.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              '${sc.index + 1}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.dramaticCrimson,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Title + duration / lines
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isSceneComplete(sc.index) && _sceneResults[sc.index] != null
                      ? sc.title ?? 'Scene ${sc.index + 1}'
                      : 'Generate ${sc.title ?? "Scene ${sc.index + 1}"}',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Text(
                      formatDuration(_currentDurationSec),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.stageGold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$_currentLineCount ${_currentLineCount == 1 ? "line" : "lines"}',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: AppColors.sceneGray),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Swipe hint chevrons
          if (_canGoPrev || _canGoNext) ...[
            Icon(
              _canGoPrev ? Icons.chevron_left : Icons.chevron_right,
              size: 18,
              color: AppColors.sceneGray.withValues(alpha: 0.3),
            ),
            if (_canGoPrev && _canGoNext) const SizedBox(width: 2),
            if (_canGoPrev && _canGoNext)
              Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.sceneGray.withValues(alpha: 0.3),
              ),
          ],
        ],
      ),
    );
  }

  // ── Action button row ────────────────────────────────────────────

  Widget _buildActionButtonRow(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          // ── Merge All ─────────────────────────────────────────
          Expanded(
            child: _actionButton(
              icon: Icons.merge,
              label: 'Merge All',
              enabled: _allScenesHaveVideo,
              onTap: () => _showPlaceholder('Merge all scenes'),
            ),
          ),
          const SizedBox(width: 6),
          // ── Watch Full ────────────────────────────────────────
          Expanded(
            child: _actionButton(
              icon: Icons.play_circle_outline,
              label: 'Watch Full',
              enabled: _allScenesMerged,
              onTap: () => _showPlaceholder('Watch full video'),
            ),
          ),
          const SizedBox(width: 6),
          // ── Share / Export ────────────────────────────────────
          Expanded(
            child: _actionButton(
              icon: Icons.ios_share,
              label: 'Export',
              enabled: _allScenesMerged,
              onTap: () => _showPlaceholder('Share or export'),
            ),
          ),
        ],
      ),
    );
  }

  /// A compact action button for the header row.
  Widget _actionButton({
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final fgColor = enabled
        ? AppColors.dramaticCrimson
        : AppColors.sceneGray.withValues(alpha: 0.45);
    final bgColor = enabled
        ? AppColors.dramaticCrimson.withValues(alpha: 0.08)
        : AppColors.sceneGray.withValues(alpha: 0.06);

    return Material(
      borderRadius: BorderRadius.circular(8),
      color: bgColor,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fgColor),
              const SizedBox(height: 2),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fgColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Page: Setup mode (cost + button, not yet generated) ───────────

  Widget _buildSetupPage(
    ThemeData theme,
    Scene scene,
    int durationSec,
    int lineCount,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // ── Cost Preview ────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.dramaticCrimson.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.dramaticCrimson.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.monetization_on_outlined,
                    size: 18,
                    color: AppColors.stageGold,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Cost Estimate',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _costRow(theme, 'Scene image (Stage 1)', '0.2 credits'),
              const SizedBox(height: 6),
              _costRow(theme, 'Video generation (Stage 2)', '0.5 credits'),
              const SizedBox(height: 6),
              _costRow(theme, 'Continuity + processing', '0.3 credits'),
              const Divider(height: 16),
              _costRow(theme, 'Total estimated', '1 credit', bold: true),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── Error message (if any) ──────────────────────────────
        if (_errorMessage != null && _currentScene.sceneId == scene.sceneId)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 18,
                    color: AppColors.errorRed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.errorRed,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // ── Generate Button ─────────────────────────────────────
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: (_isStarting || _generatingSceneIndex != null)
                ? null
                : () => _startGenerationForScene(scene.index),
            icon: _isStarting && _generatingSceneIndex == scene.index
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Icon(Icons.auto_awesome, size: 20),
            label: Text(
              _generatingSceneIndex != null
                  ? 'Another scene is generating...'
                  : 'Start Generation',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dramaticCrimson,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
                  AppColors.dramaticCrimson.withValues(alpha: 0.5),
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Page: Generating mode (live progress for this scene) ─────────

  Widget _buildGeneratingPage(
    ThemeData theme,
    Scene scene,
    int durationSec,
    int lineCount,
  ) {
    final segment = _getSegmentForScene(scene.index);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // ── Progress header ─────────────────────────────────────
        Row(
          children: [
            _CurtainAnimationCompact(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Generating scene image...',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // ── Single segment progress row ─────────────────────────
        if (segment != null)
          _PerSceneProgressCard(segment: segment)
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.sceneGray.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation(AppColors.dramaticCrimson),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Starting generation...',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.sceneGray),
                ),
              ],
            ),
          ),

        const SizedBox(height: 24),

        // ── Cancel button ───────────────────────────────────────
        Center(
          child: TextButton.icon(
            onPressed: _cancelGeneration,
            icon: const Icon(Icons.cancel_outlined, size: 18),
            label: const Text('Cancel'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.errorRed,
            ),
          ),
        ),
      ],
    );
  }

  // ── Page: Complete mode (thumbnail + status) ─────────────────────

  Widget _buildCompletePage(
    ThemeData theme,
    Scene scene,
    int durationSec,
    int lineCount,
    _SceneGenerationResult result,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // ── Success header ──────────────────────────────────────
        Row(
          children: [
            const Icon(
              Icons.check_circle,
              color: AppColors.successGreen,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                result.isFailed ? 'Generation failed' : 'Scene ready!',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // ── Thumbnail ───────────────────────────────────────────
        if (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              result.thumbnailUrl!,
              width: double.infinity,
              height: 160,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 160,
                decoration: BoxDecoration(
                  color: AppColors.sceneGray.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.broken_image,
                    size: 32,
                    color: AppColors.sceneGray,
                  ),
                ),
              ),
            ),
          )
        else
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: AppColors.sceneGray.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: 40,
                    color: AppColors.sceneGray.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No thumbnail available',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.sceneGray),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 16),

        // ── Status badge ────────────────────────────────────────
        Center(
          child: SegmentStatusBadge(status: result.status),
        ),

        const SizedBox(height: 20),

        // ── Regenerate button ───────────────────────────────────
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: (_generatingSceneIndex != null)
                ? null
                : () => _regenerateScene(scene),
            icon: const Icon(Icons.refresh, size: 20),
            label: const Text('Regenerate'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.stageGold,
              foregroundColor: AppColors.backstageBlack,
              disabledBackgroundColor:
                  AppColors.stageGold.withValues(alpha: 0.5),
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // ── Swipe hint ──────────────────────────────────────────
        if (_canGoNext || _canGoPrev)
          Text(
            'Swipe ${_canGoNext ? "right" : "left"} to ${_canGoNext ? "generate the next scene" : "view the previous scene"}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.sceneGray,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  // ── Cost row helper ──────────────────────────────────────────────

  Widget _costRow(
    ThemeData theme,
    String label,
    String value, {
    bool bold = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style:
                (bold ? theme.textTheme.bodyMedium : theme.textTheme.bodySmall)
                    ?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          value,
          style:
              (bold ? theme.textTheme.labelMedium : theme.textTheme.labelSmall)
                  ?.copyWith(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: bold ? AppColors.dramaticCrimson : AppColors.sceneGray,
          ),
        ),
      ],
    );
  }

  void _showPlaceholder(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature will be available in a future update.'),
      ),
    );
  }
}

// =============================================================================
// Private widgets
// =============================================================================

/// A compact progress card showing the current scene's generation status.
class _PerSceneProgressCard extends StatelessWidget {
  final SegmentProgress segment;

  const _PerSceneProgressCard({required this.segment});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.scriptWhite.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.sceneGray.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Status label row
          Row(
            children: [
              SegmentStatusBadge(status: segment.status),
              const Spacer(),
              if (segment.isStage1Running)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation(AppColors.dramaticCrimson),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // Thumbnail preview
          if (segment.thumbnailUrl != null && segment.thumbnailUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                segment.thumbnailUrl!,
                width: double.infinity,
                height: 120,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            )
          else
            Container(
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.sceneGray.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Icon(
                  Icons.image_outlined,
                  size: 32,
                  color: AppColors.sceneGray.withValues(alpha: 0.3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// Curtain animation — compact theater loading effect
// =============================================================================

/// A compact animated gradient bar shown during active generation,
/// per the branding guide's theater-curtain / stage-lighting effect.
class _CurtainAnimationCompact extends StatefulWidget {
  @override
  State<_CurtainAnimationCompact> createState() =>
      _CurtainAnimationCompactState();
}

class _CurtainAnimationCompactState extends State<_CurtainAnimationCompact>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: 32,
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(
              colors: [
                AppColors.dramaticCrimson
                    .withValues(alpha: 0.3 + _animation.value * 0.7),
                AppColors.stageGold
                    .withValues(alpha: 0.3 + _animation.value * 0.7),
                AppColors.dramaticCrimson
                    .withValues(alpha: 0.3 + _animation.value * 0.7),
              ],
            ),
          ),
        );
      },
    );
  }
}
