/// Character API service — CRUD for character profiles and reference images.
///
/// Communicates with the `/api/v1/characters` endpoints.
library;

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/network/api_client.dart';

/// Service for character CRUD and reference image management
/// via the Dramatix API.
class CharacterRepository {
  CharacterRepository({required ApiClient apiClient}) : _client = apiClient;

  final ApiClient _client;

  // -------------------------------------------------------------------------
  // Character CRUD
  // -------------------------------------------------------------------------

  /// Create a new character profile.
  Future<Character> createCharacter({
    required String name,
    String? storyId,
    String? role,
    Map<String, dynamic>? visualAttributes,
    Map<String, dynamic>? voiceAttributes,
    List<String>? personalityTraits,
    Map<String, dynamic>? speechPatterns,
    List<dynamic>? relationships,
    bool isCastMember = false,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      if (storyId != null) 'story_id': storyId,
      if (role != null) 'role': role,
      if (visualAttributes != null) 'visual_attributes': visualAttributes,
      if (voiceAttributes != null) 'voice_attributes': voiceAttributes,
      if (personalityTraits != null) 'personality_traits': personalityTraits,
      if (speechPatterns != null) 'speech_patterns': speechPatterns,
      if (relationships != null) 'relationships': relationships,
      'is_cast_member': isCastMember,
    };
    final data = await _client.post('/characters', body: body);
    return Character.fromJson(data);
  }

  /// Get a single character by ID, including reference images.
  Future<Character?> getCharacter(String characterId) async {
    try {
      final data = await _client.get('/characters/$characterId');
      return Character.fromJson(data);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// List characters for a story.
  Future<List<Character>> listByStory(String storyId) async {
    final data = await _client.get('/characters?story_id=$storyId');
    return (data['items'] as List<dynamic>)
        .map((c) => Character.fromJson(c as Map<String, dynamic>))
        .toList();
  }

  /// List characters in the user's cast library.
  Future<CharacterListResult> listCastLibrary({
    String? search,
    String sortBy = 'updated_at',
    bool sortDesc = true,
    int limit = 50,
    int offset = 0,
  }) async {
    final params = <String, String>{
      'cast_library': 'true',
      'limit': limit.toString(),
      'offset': offset.toString(),
      'sort_by': sortBy,
      'sort_desc': sortDesc.toString(),
    };
    if (search != null && search.isNotEmpty) params['search'] = search;

    final queryString =
        params.entries.map((e) => '${e.key}=${e.value}').join('&');
    final data = await _client.get('/characters?$queryString');

    return CharacterListResult(
      characters: (data['items'] as List<dynamic>)
          .map((c) => Character.fromJson(c as Map<String, dynamic>))
          .toList(),
      total: data['total'] as int,
      limit: data['limit'] as int,
      offset: data['offset'] as int,
    );
  }

  /// Update a character's fields. Only provided fields are sent.
  Future<Character> updateCharacter(
    String characterId, {
    String? name,
    String? role,
    Map<String, dynamic>? visualAttributes,
    Map<String, dynamic>? voiceAttributes,
    List<String>? personalityTraits,
    Map<String, dynamic>? speechPatterns,
    List<dynamic>? relationships,
    bool? isCastMember,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (role != null) body['role'] = role;
    if (visualAttributes != null) body['visual_attributes'] = visualAttributes;
    if (voiceAttributes != null) body['voice_attributes'] = voiceAttributes;
    if (personalityTraits != null) {
      body['personality_traits'] = personalityTraits;
    }
    if (speechPatterns != null) body['speech_patterns'] = speechPatterns;
    if (relationships != null) body['relationships'] = relationships;
    if (isCastMember != null) body['is_cast_member'] = isCastMember;

    final data = await _client.patch('/characters/$characterId', body: body);
    return Character.fromJson(data);
  }

  /// Delete a character and all associated reference images.
  Future<void> deleteCharacter(String characterId) async {
    await _client.delete('/characters/$characterId');
  }

  // -------------------------------------------------------------------------
  // Reference Images
  // -------------------------------------------------------------------------

  /// Add a reference image by URL (no file upload).
  Future<CharacterRef> addReferenceImage({
    required String characterId,
    required String imageUrl,
    String imageType = 'portrait',
    String generatedBy = 'user_uploaded',
  }) async {
    final data = await _client.post('/characters/$characterId/refs', body: {
      'image_url': imageUrl,
      'image_type': imageType,
      'generated_by': generatedBy,
    },);
    return CharacterRef.fromJson(data);
  }

  /// Upload a reference image file via multipart form data.
  ///
  /// The image is picked from the device and uploaded to R2/MinIO
  /// via the backend. Returns the created [CharacterRef] with the
  /// resolved public URL.
  Future<CharacterRef> uploadReferenceImage({
    required String characterId,
    required String filePath,
    String imageType = 'portrait',
  }) async {
    final data = await _client.uploadFile(
      '/characters/$characterId/refs/upload?image_type=$imageType',
      filePath: filePath,
      fieldName: 'file',
    );
    return CharacterRef.fromJson(data);
  }

  /// Remove a reference image from a character.
  Future<void> removeReferenceImage({
    required String characterId,
    required String refId,
  }) async {
    await _client.delete('/characters/$characterId/refs/$refId');
  }

  /// Auto-generate a reference image using the Gemini image model.
  ///
  /// The backend builds an image generation prompt from the character's
  /// visual attributes, generates the image via Gemini, and uploads it
  /// to R2/MinIO. Returns the created [CharacterRef].
  Future<CharacterRef> generateReferenceImage({
    required String characterId,
    String imageType = 'portrait',
  }) async {
    final data = await _client.post(
      '/characters/$characterId/generate-ref?image_type=$imageType',
    );
    return CharacterRef.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // AI Character Generation
  // -------------------------------------------------------------------------

  /// Auto-generate characters from a story premise using AI.
  ///
  /// Calls `POST /api/v1/characters/auto-generate` with the story ID
  /// and desired character count. Returns the list of generated characters.
  ///
  /// Throws [ApiException] on AI provider errors or validation failures.
  Future<List<Character>> generateCharacters({
    required String storyId,
    int count = 2,
  }) async {
    final data = await _client.post(
      '/characters/auto-generate',
      body: {
        'story_id': storyId,
        'count': count,
      },
    );
    return (data['items'] as List<dynamic>)
        .map((c) => Character.fromJson(c as Map<String, dynamic>))
        .toList();
  }
}

/// Paginated character list result.
class CharacterListResult {
  final List<Character> characters;
  final int total;
  final int limit;
  final int offset;

  const CharacterListResult({
    required this.characters,
    required this.total,
    required this.limit,
    required this.offset,
  });
}
