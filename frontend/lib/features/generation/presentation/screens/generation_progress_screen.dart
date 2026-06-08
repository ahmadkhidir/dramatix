/// Generation Progress screen — live view of the two-stage pipeline.
///
/// Shows per-segment status with stage-level granularity:
/// pending → stage1_running → stage1_completed → completed / failed.
///
/// Stage 2 (video generation) arrives in Slice 1.9.
/// WebSocket-driven updates arrive in Slice 1.9 / 1.11.
///
/// See docs/Dramatix/screens.md#11-generation-progress.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/auth/data/repositories/auth_repository.dart';
import 'package:dramatix/features/generation/data/repositories/generation_repository.dart';
import 'package:dramatix/features/generation/presentation/widgets/segment_status_badge.dart';

/// Live progress tracker for story generation.
///
/// On init, calls the start-generation API, then polls progress
/// every 2 seconds until all segments complete or the user cancels.
class GenerationProgressScreen extends StatefulWidget {
  final String storyId;

  const GenerationProgressScreen({super.key, required this.storyId});

  @override
  State<GenerationProgressScreen> createState() =>
      _GenerationProgressScreenState();
}

class _GenerationProgressScreenState extends State<GenerationProgressScreen> {
  late final GenerationRepository _repository;

  GenerationProgress? _progress;
  bool _isLoading = true;
  bool _isCancelling = false;
  String? _errorMessage;
  Timer? _pollTimer;

  // -------------------------------------------------------------------------
  // Lifecycle
  // -------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    // Obtain ApiClient via the AuthRepository (simplest DI path for MVP).
    final authRepo = AuthRepository();
    _repository = GenerationRepository(apiClient: ApiClient(authRepository: authRepo));

    _startGeneration();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Actions
  // -------------------------------------------------------------------------

  Future<void> _startGeneration() async {
    try {
      await _repository.startGeneration(widget.storyId);
      await _fetchProgress();
      _startPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _fetchProgress() async {
    try {
      final progress = await _repository.getProgress(widget.storyId);
      if (!mounted) return;
      setState(() {
        _progress = progress;
        _isLoading = false;
      });
    } catch (e) {
      // Silently retry on the next poll
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _fetchProgress();
    });
  }

  Future<void> _cancelGeneration() async {
    setState(() => _isCancelling = true);
    try {
      await _repository.cancelGeneration(widget.storyId);
      if (!mounted) return;
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to cancel: $e')),
      );
    }
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backstageBlack,
      appBar: AppBar(
        backgroundColor: AppColors.backstageBlack,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.scriptWhite),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Generation',
          style: GoogleFonts.inter(
            color: AppColors.scriptWhite,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          if (_progress != null && _progress!.status == 'generating')
            TextButton(
              onPressed: _isCancelling ? null : _cancelGeneration,
              child: _isCancelling
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(AppColors.scriptWhite),
                      ),
                    )
                  : Text(
                      'Cancel',
                      style: GoogleFonts.inter(color: AppColors.errorRed),
                    ),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.dramaticCrimson),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.errorRed, size: 48),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: GoogleFonts.inter(color: AppColors.scriptWhite),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _errorMessage = null;
                    _isLoading = true;
                  });
                  _startGeneration();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.dramaticCrimson,
                ),
                child: Text('Retry', style: GoogleFonts.inter(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    final progress = _progress;
    if (progress == null) return const SizedBox.shrink();

    return Column(
      children: [
        _buildHeader(progress),
        const SizedBox(height: 8),
        _buildOverallProgress(progress),
        const SizedBox(height: 16),
        Expanded(child: _buildSegmentList(progress)),
      ],
    );
  }

  // ── Header ──────────────────────────────────────────────────

  Widget _buildHeader(GenerationProgress progress) {
    final isComplete = progress.status == 'completed';
    final isGenerating = progress.status == 'generating';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        children: [
          if (isGenerating)
            _CurtainAnimation()
          else if (isComplete)
            const Icon(Icons.check_circle, color: AppColors.successGreen, size: 40),
          const SizedBox(height: 12),
          Text(
            isComplete
                ? 'Your story is ready!'
                : 'Your cast is performing...',
            style: GoogleFonts.playfairDisplay(
              color: AppColors.scriptWhite,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ── Overall Progress Bar ────────────────────────────────────

  Widget _buildOverallProgress(GenerationProgress progress) {
    final total = progress.totalSegments;
    // Count segments that have completed Stage 1 at minimum
    final done = progress.segments
        .where(
          (s) =>
              s.status == 'stage1_completed' ||
              s.status == 'stage2_running' ||
              s.status == 'completed',
        )
        .length;
    final ratio = total > 0 ? done / total : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$done of $total scenes',
                style: GoogleFonts.inter(
                  color: AppColors.sceneGray,
                  fontSize: 13,
                ),
              ),
              Text(
                '${(ratio * 100).toInt()}%',
                style: GoogleFonts.inter(
                  color: AppColors.stageGold,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              backgroundColor: AppColors.sceneGray.withValues(alpha: 0.3),
              valueColor: const AlwaysStoppedAnimation(AppColors.dramaticCrimson),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  // ── Segment List ────────────────────────────────────────────

  Widget _buildSegmentList(GenerationProgress progress) {
    if (progress.segments.isEmpty) {
      return Center(
        child: Text(
          'No scenes to generate.',
          style: GoogleFonts.inter(color: AppColors.sceneGray),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: progress.segments.length,
      itemBuilder: (context, index) {
        return _SegmentRow(segment: progress.segments[index], index: index);
      },
    );
  }
}

// =============================================================================
// Private widgets
// =============================================================================

/// A single row in the segment list showing status, thumbnail, and metadata.
class _SegmentRow extends StatelessWidget {
  final SegmentProgress segment;
  final int index;

  const _SegmentRow({required this.segment, required this.index});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scriptWhite.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.sceneGray.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          // Segment number
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: segment.isFailed
                  ? AppColors.errorRed.withValues(alpha: 0.15)
                  : AppColors.stageGold.withValues(alpha: 0.15),
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: GoogleFonts.inter(
                  color: segment.isFailed ? AppColors.errorRed : AppColors.stageGold,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Scene title + status
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  segment.sceneTitle.isNotEmpty
                      ? segment.sceneTitle
                      : 'Scene ${index + 1}',
                  style: GoogleFonts.inter(
                    color: AppColors.scriptWhite,
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                SegmentStatusBadge(status: segment.status),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Thumbnail placeholder or actual image
          _buildThumbnail(),
        ],
      ),
    );
  }

  Widget _buildThumbnail() {
    if (segment.thumbnailUrl != null && segment.thumbnailUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          segment.thumbnailUrl!,
          width: 64,
          height: 36,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _thumbnailPlaceholder(),
        ),
      );
    }

    if (segment.isStage1Running) {
      return _thumbnailPlaceholder(showSpinner: true);
    }

    return _thumbnailPlaceholder();
  }

  Widget _thumbnailPlaceholder({bool showSpinner = false}) {
    return Container(
      width: 64,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.sceneGray.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: showSpinner
          ? const Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(AppColors.dramaticCrimson),
                ),
              ),
            )
          : Center(
              child: Icon(
                Icons.image_outlined,
                size: 18,
                color: AppColors.sceneGray.withValues(alpha: 0.5),
              ),
            ),
    );
  }
}

// =============================================================================
// Curtain animation — theater loading effect
// =============================================================================

/// A simple animated theater-curtain or stage-lighting effect shown
/// during active generation, per the branding guide.
class _CurtainAnimation extends StatefulWidget {
  @override
  State<_CurtainAnimation> createState() => _CurtainAnimationState();
}

class _CurtainAnimationState extends State<_CurtainAnimation>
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
          width: 80,
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(
              colors: [
                AppColors.dramaticCrimson.withValues(alpha: 0.3 + _animation.value * 0.7),
                AppColors.stageGold.withValues(alpha: 0.3 + _animation.value * 0.7),
                AppColors.dramaticCrimson.withValues(alpha: 0.3 + _animation.value * 0.7),
              ],
            ),
          ),
        );
      },
    );
  }
}
