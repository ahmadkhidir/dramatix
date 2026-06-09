/// Scene API service — CRUD and orchestration for story scenes.
///
/// Communicates with the `/api/v1/scenes` endpoints.
library;

import 'package:dramatix/core/domain/entities/scene.dart';
import 'package:dramatix/core/network/api_client.dart';

/// Service for scene CRUD, reorder, split, merge, and auto-plan
/// via the Dramatix API.
class SceneRepository {
  SceneRepository({required ApiClient apiClient}) : _client = apiClient;

  final ApiClient _client;

  // -------------------------------------------------------------------------
  // Scene CRUD
  // -------------------------------------------------------------------------

  /// Create a new scene at the end of a story.
  Future<Scene> createScene({
    required String storyId,
    String? title,
    Map<String, dynamic>? setting,
    String? mood,
    List<String>? charactersPresent,
    String? primarySpeaker,
    String? primaryListener,
    String? transitionIn,
    String? transitionOut,
    List<dynamic>? actions,
  }) async {
    final body = <String, dynamic>{
      'story_id': storyId,
      if (title != null) 'title': title,
      if (setting != null) 'setting': setting,
      if (mood != null) 'mood': mood,
      if (charactersPresent != null)
        'characters_present': charactersPresent,
      if (primarySpeaker != null) 'primary_speaker': primarySpeaker,
      if (primaryListener != null)
        'primary_listener': primaryListener,
      if (transitionIn != null) 'transition_in': transitionIn,
      if (transitionOut != null) 'transition_out': transitionOut,
      if (actions != null) 'actions': actions,
    };
    final data = await _client.post('/scenes', body: body);
    return Scene.fromJson(data);
  }

  /// List all scenes for a story, ordered by index.
  Future<List<Scene>> listScenes(String storyId) async {
    final data = await _client.get('/scenes?story_id=$storyId');
    final items = data['items'] as List<dynamic>;
    return items
        .map((e) => Scene.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Get a single scene by ID.
  Future<Scene> getScene(String sceneId) async {
    final data = await _client.get('/scenes/$sceneId');
    return Scene.fromJson(data);
  }

  /// Update a scene's fields.
  Future<Scene> updateScene(
    String sceneId, {
    String? title,
    Map<String, dynamic>? setting,
    String? mood,
    List<String>? charactersPresent,
    String? primarySpeaker,
    String? primaryListener,
    String? transitionIn,
    String? transitionOut,
    List<dynamic>? actions,
    List<Map<String, dynamic>>? dialogueScript,
    int? estimatedDurationSec,
  }) async {
    final body = <String, dynamic>{};
    if (title != null) body['title'] = title;
    if (setting != null) body['setting'] = setting;
    if (mood != null) body['mood'] = mood;
    if (charactersPresent != null) {
      body['characters_present'] = charactersPresent;
    }
    if (primarySpeaker != null) body['primary_speaker'] = primarySpeaker;
    if (primaryListener != null) {
      body['primary_listener'] = primaryListener;
    }
    if (transitionIn != null) body['transition_in'] = transitionIn;
    if (transitionOut != null) body['transition_out'] = transitionOut;
    if (actions != null) body['actions'] = actions;
    if (dialogueScript != null) body['dialogue_script'] = dialogueScript;
    if (estimatedDurationSec != null) {
      body['estimated_duration_sec'] = estimatedDurationSec;
    }

    final data = await _client.patch('/scenes/$sceneId', body: body);
    return Scene.fromJson(data);
  }

  /// Delete a scene and re-index remaining scenes.
  Future<void> deleteScene(String sceneId) async {
    await _client.delete('/scenes/$sceneId');
  }

  // -------------------------------------------------------------------------
  // Reorder
  // -------------------------------------------------------------------------

  /// Reorder all scenes in a story.
  Future<List<Scene>> reorderScenes(
    String storyId,
    List<String> sceneOrder,
  ) async {
    final data = await _client.put('/scenes/reorder', body: {
      'story_id': storyId,
      'scene_order': sceneOrder,
    },);
    final items = data['items'] as List<dynamic>;
    return items
        .map((e) => Scene.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // -------------------------------------------------------------------------
  // Split / Merge
  // -------------------------------------------------------------------------

  /// Split a scene into two.
  Future<Map<String, dynamic>> splitScene(
    String sceneId, {
    String? splitAfterCharacterId,
    String? newTitle,
    Map<String, dynamic>? newSetting,
    String? newMood,
  }) async {
    final body = <String, dynamic>{};
    if (splitAfterCharacterId != null) {
      body['split_after_character_id'] = splitAfterCharacterId;
    }
    if (newTitle != null) body['new_title'] = newTitle;
    if (newSetting != null) body['new_setting'] = newSetting;
    if (newMood != null) body['new_mood'] = newMood;

    return await _client.post('/scenes/$sceneId/split', body: body);
  }

  /// Merge consecutive scenes into one.
  Future<Scene> mergeScenes(
    List<String> sceneIds, {
    String? mergedTitle,
  }) async {
    final body = <String, dynamic>{
      'scene_ids': sceneIds,
      if (mergedTitle != null) 'merged_title': mergedTitle,
    };
    final data = await _client.post('/scenes/merge', body: body);
    return Scene.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Auto-plan
  // -------------------------------------------------------------------------

  /// Auto-generate a scene plan from the story premise using AI.
  Future<List<Scene>> autoPlan({
    required String storyId,
    required String premise,
    required List<String> characterIds,
    String? genre,
  }) async {
    final body = <String, dynamic>{
      'story_id': storyId,
      'premise': premise,
      'character_ids': characterIds,
      if (genre != null) 'genre': genre,
    };
    final data = await _client.post('/scenes/auto-plan', body: body);
    final items = data['items'] as List<dynamic>;
    return items
        .map((e) => Scene.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Check if a story's scenes are valid to proceed to dialogue editing.
  Future<Map<String, dynamic>> validate(String storyId) async {
    return await _client.get('/scenes/validate?story_id=$storyId');
  }

  // -------------------------------------------------------------------------
  // Dialogue
  // -------------------------------------------------------------------------

  /// Save dialogue script for a scene, and optionally update other fields.
  Future<Scene> saveDialogue(
    String sceneId, {
    required List<Map<String, dynamic>> dialogueScript,
    int? estimatedDurationSec,
    String? primarySpeaker,
    String? primaryListener,
  }) async {
    return updateScene(
      sceneId,
      dialogueScript: dialogueScript,
      estimatedDurationSec: estimatedDurationSec,
      primarySpeaker: primarySpeaker,
      primaryListener: primaryListener,
    );
  }

  // -------------------------------------------------------------------------
  // Voice Preview
  // -------------------------------------------------------------------------

  /// Request a TTS voice preview of a dialogue line.
  Future<Map<String, dynamic>> voicePreview(
    String sceneId, {
    required String lineText,
    required String speakerId,
    String emotion = 'neutral',
  }) async {
    return await _client.post('/scenes/$sceneId/voice-preview', body: {
      'line_text': lineText,
      'speaker_id': speakerId,
      'emotion': emotion,
    },);
  }
}
