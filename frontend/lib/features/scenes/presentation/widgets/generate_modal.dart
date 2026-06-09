/// Generate Modal — bottom sheet for per-scene generation controls.
///
/// Displayed when the user taps "Generate Scene" in Scene Studio.
/// Swipe left/right to navigate between scenes. Each scene page
/// shows cost estimate, a launch button, and a progress placeholder.
/// A fixed header row shows the current scene info and three
/// story-level action buttons: Merge All, Watch Full, Share/Export.
///
/// See docs/Dramatix/screens.md#9-scene-studio--per-scene-builder for spec.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/scene.dart' show Scene;
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/scenes/presentation/widgets/dialogue_helpers.dart'
    show formatDuration;

/// Bottom modal sheet for scene generation with swipeable pages.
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

  // Placeholder — will be driven by real generation state in a future slice.
  final _allScenesHaveVideo = false;
  final _allScenesMerged = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ── Computed ──────────────────────────────────────────────────────

  Scene get _currentScene => widget.scenes[_currentIndex];

  int get _currentDurationSec =>
      _currentScene.estimatedDurationSec ?? 0;

  int get _currentLineCount =>
      widget.dialogueLineCounts[_currentScene.sceneId] ?? 0;

  bool get _canGoNext => _currentIndex < widget.scenes.length - 1;
  bool get _canGoPrev => _currentIndex > 0;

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
        maxHeight: MediaQuery.of(context).size.height * 0.65,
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
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.scenes.length,
                onPageChanged: (i) => setState(() => _currentIndex = i),
                itemBuilder: (context, i) {
                  final sc = widget.scenes[i];
                  final durSec = sc.estimatedDurationSec ?? 0;
                  final lines =
                      widget.dialogueLineCounts[sc.sceneId] ?? 0;
                  return _buildScenePage(theme, sc, durSec, lines);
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
                  'Generate ${sc.title ?? "Scene ${sc.index + 1}"}',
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
  ///
  /// When [enabled] is false the button renders with muted colors and
  /// reduced opacity; when true the button uses the full accent palette.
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

  // ── Per-scene page ───────────────────────────────────────────────

  Widget _buildScenePage(
      ThemeData theme, Scene scene, int durationSec, int lineCount) {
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
                  const Icon(Icons.monetization_on_outlined,
                      size: 18, color: AppColors.stageGold),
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
              _costRow(
                  theme, 'Video generation (Stage 2)', '0.5 credits'),
              const SizedBox(height: 6),
              _costRow(theme, 'Continuity + processing', '0.3 credits'),
              const Divider(height: 16),
              _costRow(theme, 'Total estimated', '1 credit', bold: true),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── Generate Button ─────────────────────────────────────
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: () => _showPlaceholder(
              'Generation for ${scene.title ?? "Scene ${scene.index + 1}"}',
            ),
            icon: const Icon(Icons.auto_awesome, size: 20),
            label: const Text('Start Generation'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dramaticCrimson,
              foregroundColor: Colors.white,
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // ── Generation progress placeholder ─────────────────────
        // TODO (Slice 1.11): Replace with live progress.
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.sceneGray.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.hourglass_empty,
                  size: 20,
                  color: AppColors.sceneGray.withValues(alpha: 0.4)),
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
      ],
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────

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

  void _showPlaceholder(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature will be available in a future update.'),
      ),
    );
  }
}
