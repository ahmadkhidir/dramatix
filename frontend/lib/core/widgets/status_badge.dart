/// StatusBadge — colored label indicating a story or segment status.
///
/// Colors:
///   - draft:        gray
///   - planning:     blue
///   - generating:   blue (animated pulse)
///   - completed:    green
///   - failed:       red
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A compact status badge used on story cards, detail screens, and segments.
class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  Color get _color {
    switch (status.toLowerCase()) {
      case 'draft':
        return AppColors.sceneGray;
      case 'planning':
        return Colors.blue;
      case 'generating':
        return Colors.blue;
      case 'completed':
      case 'ready':
        return AppColors.successGreen;
      case 'failed':
        return AppColors.errorRed;
      default:
        return AppColors.sceneGray;
    }
  }

  String get _label {
    switch (status.toLowerCase()) {
      case 'draft':
        return 'Draft';
      case 'planning':
        return 'Planning';
      case 'generating':
        return 'Generating';
      case 'completed':
        return 'Ready';
      case 'ready':
        return 'Ready';
      case 'failed':
        return 'Failed';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _label,
        style: TextStyle(
          color: _color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
