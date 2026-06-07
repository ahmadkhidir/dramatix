/// Services provider — holds API client and domain service instances.
///
/// Created once at the app root and injected via Provider.
/// Depends on AuthService for JWT token retrieval.
library;

import 'package:flutter/foundation.dart';

import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/character_service.dart';
import '../services/scene_service.dart';
import '../services/story_service.dart';
import '../services/user_service.dart';

/// Central provider for API clients and domain services.
///
/// Add this to the widget tree above `MaterialApp.router` alongside
/// `AuthProvider`, and access via `context.read<ServicesProvider>()`.
class ServicesProvider extends ChangeNotifier {
  ServicesProvider({required AuthService authService})
      : _apiClient = ApiClient(authService: authService) {
    _userService = UserService(apiClient: _apiClient);
    _storyService = StoryService(apiClient: _apiClient);
    _characterService = CharacterService(apiClient: _apiClient);
    _sceneService = SceneService(apiClient: _apiClient);
  }

  late final ApiClient _apiClient;
  late final UserService _userService;
  late final StoryService _storyService;
  late final CharacterService _characterService;
  late final SceneService _sceneService;

  /// Service for user profile operations.
  UserService get userService => _userService;

  /// Service for story CRUD and dashboard data.
  StoryService get storyService => _storyService;

  /// Service for character CRUD and reference image management.
  CharacterService get characterService => _characterService;

  /// Service for scene CRUD, reorder, split, merge, and auto-plan.
  SceneService get sceneService => _sceneService;

  @override
  void dispose() {
    _apiClient.dispose();
    super.dispose();
  }
}
