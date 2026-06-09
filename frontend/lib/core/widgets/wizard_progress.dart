/// WizardProgress — horizontal step indicator for the story creation flow.
///
/// Displays "Step X of N" label plus horizontal step dots showing
/// completed (green), current (crimson), and upcoming (gray) steps.
///
/// Used on all wizard screens: New Story Setup, Character Creator,
/// Scene Planner, Scene Studio.
///
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A horizontal step indicator for wizard-style multi-step flows.
///
/// Shows the current position and total steps as a labeled bar with
/// colored dots representing progress.
class WizardProgress extends StatelessWidget {
  /// The current step number (1-based).
  final int currentStep;

  /// The total number of steps in this wizard.
  final int totalSteps;

  /// Optional labels for each step (shown as tooltip / accessibility).
  final List<String>? stepLabels;

  const WizardProgress({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.stepLabels,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
              child: Tooltip(
                message: stepLabels != null && i < stepLabels!.length
                    ? stepLabels![i]
                    : 'Step $step',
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
              ),
            );
          }),
        ],
      ),
    );
  }
}
