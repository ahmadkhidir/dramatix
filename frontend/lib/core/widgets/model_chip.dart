/// ModelChip — compact label showing the selected AI model tier.
///
/// Displays the model name (Spotlight, Limelight, Premiere) with
/// a cost indicator.
/// See docs/Dramatix/screens.md#shared-components.
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A small label showing the selected model tier.
class ModelChip extends StatelessWidget {
  final String modelName;

  const ModelChip({super.key, required this.modelName});

  Color get _color {
    switch (modelName.toLowerCase()) {
      case 'spotlight':
        return AppColors.stageGold;
      case 'limelight':
        return Colors.purple;
      case 'premiere':
        return AppColors.dramaticCrimson;
      default:
        return AppColors.sceneGray;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome, size: 12, color: _color),
          const SizedBox(width: 4),
          Text(
            modelName,
            style: TextStyle(
              color: _color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
