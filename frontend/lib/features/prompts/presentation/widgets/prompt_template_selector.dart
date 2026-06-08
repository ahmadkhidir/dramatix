/// Prompt template selector widget.
///
/// Displays available prompt templates as selectable chips or cards.
/// Each template has a name, description, and intensity levels for
/// Stage 1 and Stage 2 prompt assembly.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A prompt template definition as returned by the API.
class PromptTemplate {
  final String id;
  final String name;
  final String description;
  final String stage1Intensity;
  final String stage2Intensity;

  const PromptTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.stage1Intensity,
    required this.stage2Intensity,
  });

  factory PromptTemplate.fromJson(Map<String, dynamic> json) {
    return PromptTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      stage1Intensity: json['stage1_intensity'] as String,
      stage2Intensity: json['stage2_intensity'] as String,
    );
  }

  /// Human-readable intensity label.
  String get intensityLabel {
    switch (stage1Intensity) {
      case 'minimal':
        return 'Quick & Simple';
      case 'low':
        return 'Light Detail';
      case 'medium':
        return 'Balanced';
      case 'high':
        return 'Rich Detail';
      default:
        return stage1Intensity;
    }
  }
}

/// A horizontal scrollable selector for prompt templates.
///
/// Displays each template as a tappable chip with name and
/// brief description. The selected template is highlighted
/// with the Dramatic Crimson accent.
class PromptTemplateSelector extends StatelessWidget {
  const PromptTemplateSelector({
    super.key,
    required this.templates,
    required this.selectedId,
    required this.onSelected,
  });

  /// Available prompt templates.
  final List<PromptTemplate> templates;

  /// Currently selected template ID.
  final String selectedId;

  /// Called when the user taps a template.
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    if (templates.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Prompt Style',
            style: theme.textTheme.titleSmall?.copyWith(
              color: AppColors.sceneGray,
            ),
          ),
        ),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: templates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final template = templates[index];
              final isSelected = template.id == selectedId;
              return _TemplateChip(
                template: template,
                isSelected: isSelected,
                onTap: () => onSelected(template.id),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A single template chip card.
class _TemplateChip extends StatelessWidget {
  const _TemplateChip({
    required this.template,
    required this.isSelected,
    required this.onTap,
  });

  final PromptTemplate template;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 160,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.dramaticCrimson.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.dramaticCrimson : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              template.name,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? AppColors.dramaticCrimson
                    : theme.colorScheme.onSurface,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              template.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.sceneGray,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.dramaticCrimson.withValues(alpha: 0.2)
                    : AppColors.sceneGray.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                template.intensityLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isSelected ? AppColors.dramaticCrimson : AppColors.sceneGray,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
