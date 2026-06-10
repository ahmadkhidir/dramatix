/// CharacterRelationship API service — CRUD for relationship edges.
///
/// Communicates with the `/api/v1/stories/{story_id}/relationships` endpoints.
library;

import 'package:dramatix/core/domain/entities/character_relationship.dart';
import 'package:dramatix/core/network/api_client.dart';

/// Service for character relationship management via the Dramatix API.
class CharacterRelationshipRepository {
  CharacterRelationshipRepository({required ApiClient apiClient})
      : _client = apiClient;

  final ApiClient _client;

  /// List all relationships for a story.
  Future<List<CharacterRelationship>> listByStory(String storyId) async {
    final data = await _client.get('/stories/$storyId/relationships');
    final items = data['relationships'] as List<dynamic>;
    return items
        .map((r) =>
            CharacterRelationship.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// Create a new relationship.
  Future<CharacterRelationship> create({
    required String storyId,
    required String fromCharacterId,
    required String toCharacterId,
    required String description,
  }) async {
    final body = <String, dynamic>{
      'from_character_id': fromCharacterId,
      'to_character_id': toCharacterId,
      'description': description,
    };
    final data = await _client.post(
      '/stories/$storyId/relationships',
      body: body,
    );
    return CharacterRelationship.fromJson(data);
  }

  /// Update a relationship's description.
  Future<CharacterRelationship> update({
    required String storyId,
    required String relationshipId,
    required String description,
  }) async {
    final body = <String, dynamic>{
      'description': description,
    };
    final data = await _client.patch(
      '/stories/$storyId/relationships/$relationshipId',
      body: body,
    );
    return CharacterRelationship.fromJson(data);
  }

  /// Delete a relationship.
  Future<void> delete({
    required String storyId,
    required String relationshipId,
  }) async {
    await _client.delete(
      '/stories/$storyId/relationships/$relationshipId',
    );
  }

  /// AI auto-generate all relationships for a story from the premise.
  Future<List<CharacterRelationship>> autoGenerate(String storyId) async {
    final data = await _client.post(
      '/stories/$storyId/relationships/auto-generate',
    );
    final items = data['relationships'] as List<dynamic>;
    return items
        .map((r) =>
            CharacterRelationship.fromJson(r as Map<String, dynamic>))
        .toList();
  }
}
