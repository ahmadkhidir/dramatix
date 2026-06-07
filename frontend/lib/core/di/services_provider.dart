/// Services provider — holds API client and domain service instances.
///
/// A plain dependency-injection container (no longer a ChangeNotifier).
/// Provided via [RepositoryProvider] at the app root. Access anywhere
/// in the widget tree via `context.read<ServicesProvider>()`.
///
/// Depends on AuthService for JWT token retrieval.
library;

import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/features/auth/data/auth_service.dart';
import 'package:dramatix/features/characters/data/character_service.dart';
import 'package:dramatix/features/scenes/data/scene_service.dart';
import 'package:dramatix/features/stories/data/story_service.dart';
import 'package:dramatix/features/profile/data/user_service.dart';

/// Central DI container for API clients and domain services.
class ServicesProvider {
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

  /// Release underlying resources (API client).
  void dispose() {
    _apiClient.dispose();
  }
}
