/// Generate Modal — bottom sheet for generation controls and export.
///
/// Displayed when the user taps "Generate Scene" in Scene Studio.
/// Contains cost estimate, launch button, progress placeholder, and
/// the Export Story action.
///
/// See docs/Dramatix/screens.md#9-scene-studio--per-scene-builder for spec.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/domain/entities/scene.dart' show Scene;
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/scenes/presentation/widgets/dialogue_helpers.dart'
    show formatDuration;

/// Bottom modal sheet for scene generation and export.
class GenerateModal extends StatelessWidget {
  const GenerateModal({
    super.key,
    required this.scene,
    required this.durationSec,
    required this.lineCount,
  });

  final Scene scene;
  final int durationSec;
  final int lineCount;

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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
                              formatDuration(durationSec),
                              style: theme.textTheme.labelSmall?.copyWith(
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
                        _costRow(
                            theme, 'Continuity + processing', '0.3 credits'),
                        const Divider(height: 16),
                        _costRow(theme, 'Total estimated', '1 credit',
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
                        textStyle: theme.textTheme.labelLarge?.copyWith(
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
                      icon: const Icon(Icons.ios_share, size: 18),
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
}
