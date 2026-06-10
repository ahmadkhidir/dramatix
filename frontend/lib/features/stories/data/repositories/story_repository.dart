/// Story API service — CRUD operations for story projects.
///
/// Communicates with the `/api/v1/stories` endpoints and
/// the `/api/v1/dashboard` aggregation endpoint.
library;

import 'package:dramatix/core/domain/entities/dashboard.dart';
import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/core/network/api_client.dart';

/// Service for story CRUD and dashboard data via the Dramatix API.
class StoryRepository {
  StoryRepository({required ApiClient apiClient}) : _client = apiClient;

  final ApiClient _client;

  // -------------------------------------------------------------------------
  // Dashboard
  // -------------------------------------------------------------------------

  /// Fetch aggregated dashboard data for the authenticated user.
  Future<DashboardData> getDashboard() async {
    final data = await _client.get('/dashboard');
    return DashboardData.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Story CRUD
  // -------------------------------------------------------------------------

  /// Create a new story project.
  Future<Story> createStory({
    required String title,
    String premise = '',
    String? genre,
    String? audience,
    String modelSelection = 'spotlight',
    String aspectRatio = '9:16',
    String language = 'en',
  }) async {
    final data = await _client.post('/stories', body: {
      'title': title,
      'premise': premise,
      if (genre != null) 'genre': genre,
      if (audience != null) 'audience': audience,
      'model_selection': modelSelection,
      'aspect_ratio': aspectRatio,
      'language': language,
    },);
    return Story.fromJson(data);
  }

  /// List the authenticated user's stories with optional filters.
  Future<StoryListResult> listStories({
    String? status,
    String? search,
    String sortBy = 'updated_at',
    bool sortDesc = true,
    int limit = 50,
    int offset = 0,
  }) async {
    final params = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
      'sort_by': sortBy,
      'sort_desc': sortDesc.toString(),
    };
    if (status != null) params['status'] = status;
    if (search != null && search.isNotEmpty) params['search'] = search;

    final queryString =
        params.entries.map((e) => '${e.key}=${e.value}').join('&');
    final data = await _client.get('/stories?$queryString');

    return StoryListResult(
      stories: (data['items'] as List<dynamic>)
          .map((s) => Story.fromJson(s as Map<String, dynamic>))
          .toList(),
      total: data['total'] as int,
      limit: data['limit'] as int,
      offset: data['offset'] as int,
    );
  }

  /// Get a single story by ID.
  Future<Story?> getStory(String storyId) async {
    try {
      final data = await _client.get('/stories/$storyId');
      return Story.fromJson(data);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Update a story's fields. Only provided fields are sent.
  Future<Story> updateStory(
    String storyId, {
    String? title,
    String? premise,
    String? genre,
    String? audience,
    String? modelSelection,
    String? aspectRatio,
    String? language,
    String? coverImageUrl,
  }) async {
    final body = <String, dynamic>{};
    if (title != null) body['title'] = title;
    if (premise != null) body['premise'] = premise;
    if (genre != null) body['genre'] = genre;
    if (audience != null) body['audience'] = audience;
    if (modelSelection != null) body['model_selection'] = modelSelection;
    if (aspectRatio != null) body['aspect_ratio'] = aspectRatio;
    if (language != null) body['language'] = language;
    if (coverImageUrl != null) body['cover_image_url'] = coverImageUrl;

    final data = await _client.patch('/stories/$storyId', body: body);
    return Story.fromJson(data);
  }

  /// Soft-delete a story.
  Future<void> deleteStory(String storyId) async {
    await _client.delete('/stories/$storyId');
  }

  /// Duplicate a story (deep copy).
  Future<Story> duplicateStory(String storyId) async {
    final data = await _client.post('/stories/$storyId/duplicate');
    return Story.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Cover image
  // -------------------------------------------------------------------------

  /// Upload a cover image for a story.
  ///
  /// [storyId] is the story UUID.
  /// [filePath] is the absolute path to the image file on the device.
  ///
  /// Returns the updated Story with the new cover_image_url.
  Future<Story> uploadCoverImage(
    String storyId,
    String filePath,
  ) async {
    final data = await _client.uploadFile(
      '/stories/$storyId/cover/upload',
      filePath: filePath,
      fieldName: 'file',
    );
    return Story.fromJson(data);
  }

  /// Auto-generate a cover image for a story using AI.
  ///
  /// [storyId] is the story UUID.
  ///
  /// Returns the updated Story with the generated cover_image_url.
  Future<Story> generateCoverImage(String storyId) async {
    final data = await _client.post(
      '/stories/$storyId/cover/generate',
    );
    return Story.fromJson(data);
  }

  /// AI batch generate a complete story structure from free-form text.
  ///
  /// Accepts free-form natural language story description, AI parses it
  /// into structured data (story, characters, relationships, scenes with
  /// dialogue). No media is generated.
  ///
  /// Returns the raw JSON map with the full generated story structure.
  Future<Map<String, dynamic>> aiGenerate(String text) async {
    final data = await _client.post(
      '/api/v1/stories/ai-generate',
      body: {'text': text},
    );
    return data;
  }
}

/// Paginated story list result.
class StoryListResult {
  final List<Story> stories;
  final int total;
  final int limit;
  final int offset;

  const StoryListResult({
    required this.stories,
    required this.total,
    required this.limit,
    required this.offset,
  });
}
