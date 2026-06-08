/// Prompt API service — preview generation prompts and browse templates.
///
/// Communicates with the `/api/v1/prompts` endpoints.
library;

import 'package:dramatix/core/network/api_client.dart';

/// Service for previewing Stage 1 and Stage 2 prompts and
/// browsing prompt templates via the Dramatix API.
class PromptRepository {
  PromptRepository({required ApiClient apiClient}) : _client = apiClient;

  final ApiClient _client;

  // ---------------------------------------------------------------------------
  // Prompt Previews
  // ---------------------------------------------------------------------------

  /// Preview the Stage 1 (scene image) prompt for a scene.
  ///
  /// Returns the structured prompt with assembled text,
  /// negative prompt tokens, and component breakdown.
  Future<Map<String, dynamic>> previewStage1({
    required String storyId,
    required String sceneId,
    String modelLabel = 'Spotlight',
    String provider = 'gemini',
    String templateId = 'balanced',
  }) async {
    return await _client.post(
      '/prompts/preview-stage1',
      body: {
        'story_id': storyId,
        'scene_id': sceneId,
        'model_label': modelLabel,
        'provider': provider,
        'template_id': templateId,
      },
    );
  }

  /// Preview the Stage 2 (video) prompt for a scene.
  ///
  /// Returns the structured prompt with dialogue directions,
  /// performance annotations, and assembled text.
  Future<Map<String, dynamic>> previewStage2({
    required String storyId,
    required String sceneId,
    String modelLabel = 'Spotlight',
    String provider = 'gemini',
    String templateId = 'balanced',
    String? previousSceneImageUrl,
  }) async {
    final body = <String, dynamic>{
      'story_id': storyId,
      'scene_id': sceneId,
      'model_label': modelLabel,
      'provider': provider,
      'template_id': templateId,
    };
    if (previousSceneImageUrl != null) {
      body['previous_scene_image_url'] = previousSceneImageUrl;
    }
    return await _client.post('/prompts/preview-stage2', body: body);
  }

  // ---------------------------------------------------------------------------
  // Templates
  // ---------------------------------------------------------------------------

  /// List available prompt templates for the Prompt Wizard.
  ///
  /// Returns templates with ids, names, descriptions, and intensity levels.
  Future<List<Map<String, dynamic>>> listTemplates() async {
    final data = await _client.getList('/prompts/templates');
    return data.cast<Map<String, dynamic>>();
  }
}
