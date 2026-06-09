/// Story Review & Launch screen — Wizard Step 5 of 5.
///
/// Final checkpoint before generation. Users review the complete story plan,
/// see estimated cost, and launch generation.
///
/// See docs/Dramatix/screens.md#10-story-review--launch-wizard-step-5 for spec.
/// See docs/Dramatix/features.md#f-010-generation-orchestrator--progress
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// Story Review & Launch — wizard step 5.
///
/// Shows a summary of the story, characters, scenes, and estimated credit
/// cost before the user confirms and launches generation.
class StoryReviewScreen extends StatefulWidget {
  /// Creates the review screen for the given story.
  const StoryReviewScreen({super.key, required this.storyId});

  /// The story being reviewed.
  final String storyId;

  @override
  State<StoryReviewScreen> createState() => _StoryReviewScreenState();
}

class _StoryReviewScreenState extends State<StoryReviewScreen> {
  @override
  void initState() {
    super.initState();
    // TODO (Slice 1.11): Load story summary, characters, scenes, and
    // estimated credit cost.
  }

  void _goBack() {
    context.pop();
  }

  void _launchGeneration() {
    context.pushNamed('generationProgress', pathParameters: {
      'storyId': widget.storyId,
    },);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Story Review & Launch'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _goBack,
          tooltip: 'Back to Dialogue Editor',
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Wizard Progress Indicator ──────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final isCurrent = i == 4; // Step 5 of 5 (0-indexed)
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Container(
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? AppColors.stageGold
                            : AppColors.stageGold.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              Text(
                'Step 5 of 5 — Review & Launch',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 32),

              // ── Placeholder ────────────────────────────────────
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 64,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.2),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Story Review & Launch',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Review your story plan and launch generation.\n'
                        'Full review coming in Slice 1.11.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Bottom Navigation Buttons ──────────────────────
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Back'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _launchGeneration,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Generate Story'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
