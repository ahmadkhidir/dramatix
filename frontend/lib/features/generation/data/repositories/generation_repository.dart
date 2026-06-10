/// Generation API service — initiate and monitor story generation.
///
/// Communicates with the `/api/v1/generation` endpoints to start
/// generation, poll progress, and cancel in-progress jobs.
library;

import 'package:dramatix/core/network/api_client.dart';

/// Data class representing a single segment's progress.
class SegmentProgress {
  final String segmentId;
  final int index;
  final String sceneTitle;
  final String status;
  final String? thumbnailUrl;
  final String? imageUrl;
  final int stage1RetryCount;

  const SegmentProgress({
    required this.segmentId,
    required this.index,
    required this.sceneTitle,
    required this.status,
    this.thumbnailUrl,
    this.imageUrl,
    this.stage1RetryCount = 0,
  });

  factory SegmentProgress.fromJson(Map<String, dynamic> json) {
    return SegmentProgress(
      segmentId: json['segment_id']?.toString() ?? '',
      index: (json['index'] as num?)?.toInt() ?? 0,
      sceneTitle: json['scene_title']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      thumbnailUrl: json['thumbnail_url']?.toString(),
      imageUrl: json['image_url']?.toString(),
      stage1RetryCount: (json['stage1_retry_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Whether Stage 1 is currently running.
  bool get isStage1Running => status == 'stage1_running';

  /// Whether Stage 1 has completed successfully.
  bool get isStage1Complete =>
      status == 'stage1_completed' || status == 'stage2_running' || status == 'completed';

  /// Whether the segment has failed.
  bool get isFailed => status == 'failed';
}

/// Data class representing the overall generation progress for a story.
class GenerationProgress {
  final String storyId;
  final String status;
  final List<SegmentProgress> segments;
  final int totalSegments;
  final int completedSegments;

  const GenerationProgress({
    required this.storyId,
    required this.status,
    required this.segments,
    required this.totalSegments,
    required this.completedSegments,
  });

  factory GenerationProgress.fromJson(Map<String, dynamic> json) {
    final segmentList = (json['segments'] as List<dynamic>?)
            ?.map((s) => SegmentProgress.fromJson(s as Map<String, dynamic>))
            .toList() ??
        [];
    return GenerationProgress(
      storyId: json['story_id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'unknown',
      segments: segmentList,
      totalSegments: (json['total_segments'] as num?)?.toInt() ?? 0,
      completedSegments: (json['completed_segments'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Service for generation endpoints via the Dramatix API.
class GenerationRepository {
  GenerationRepository({required ApiClient apiClient}) : _client = apiClient;

  final ApiClient _client;

  // -------------------------------------------------------------------------
  // Generation lifecycle
  // -------------------------------------------------------------------------

  /// Start generation for a story. Creates segments and processes Stage 1.
  Future<Map<String, dynamic>> startGeneration(String storyId) async {
    return _client.post('/generation/stories/$storyId/start');
  }

  /// Start Stage 1 generation for a single scene.
  /// Returns the scene generation response with progress data.
  Future<Map<String, dynamic>> startSceneGeneration(String sceneId) async {
    return _client.post('/generation/scenes/$sceneId/start');
  }

  /// Cancel an in-progress generation.
  Future<Map<String, dynamic>> cancelGeneration(String storyId) async {
    return _client.post('/generation/stories/$storyId/cancel');
  }

  /// Get the current generation progress for a story.
  /// Call periodically to update the Generation Progress screen.
  Future<GenerationProgress> getProgress(String storyId) async {
    final data = await _client.get('/generation/stories/$storyId/progress');
    return GenerationProgress.fromJson(data);
  }
}
