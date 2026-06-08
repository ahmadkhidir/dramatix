/// SegmentStatusBadge — colored indicator for segment pipeline progress.
///
/// Colors (per Screens spec):
///   - pending:            scene gray
///   - stage1_running:     blue (pulsing)
///   - stage1_completed:   blue-green
///   - stage2_running:     blue (pulsing)
///   - completed:          green
///   - failed:             red
///   - user_review:        amber
library;

import 'package:flutter/material.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// A compact status badge for individual segments in the generation pipeline.
class SegmentStatusBadge extends StatelessWidget {
  final String status;

  const SegmentStatusBadge({super.key, required this.status});

  Color get _color {
    switch (status.toLowerCase()) {
      case 'pending':
        return AppColors.sceneGray;
      case 'stage1_running':
      case 'stage2_running':
        return Colors.blue;
      case 'stage1_completed':
        return const Color(0xFF0D7377); // teal — stage 1 done
      case 'completed':
        return AppColors.successGreen;
      case 'failed':
        return AppColors.errorRed;
      case 'user_review':
        return AppColors.warningAmber;
      default:
        return AppColors.sceneGray;
    }
  }

  String get _label {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Waiting';
      case 'stage1_running':
        return 'Stage 1';
      case 'stage1_completed':
        return 'Image Ready';
      case 'stage2_running':
        return 'Stage 2';
      case 'completed':
        return 'Complete';
      case 'failed':
        return 'Failed';
      case 'user_review':
        return 'Review';
      default:
        return status;
    }
  }

  bool get _isRunning =>
      status.toLowerCase() == 'stage1_running' ||
      status.toLowerCase() == 'stage2_running';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isRunning)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: SizedBox(
                width: 8,
                height: 8,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  valueColor: AlwaysStoppedAnimation(_color),
                ),
              ),
            ),
          Text(
            _label,
            style: TextStyle(
              color: _color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
