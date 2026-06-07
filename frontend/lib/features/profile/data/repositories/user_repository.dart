/// User API service — profile management calls.
///
/// Communicates with `GET/PATCH/DELETE /api/v1/users/me`.
library;

import 'package:dramatix/core/domain/entities/user.dart';
import 'package:dramatix/core/network/api_client.dart';

/// Service for user profile operations via the Dramatix API.
class UserRepository {
  UserRepository({required ApiClient apiClient}) : _client = apiClient;

  final ApiClient _client;

  /// Fetch the authenticated user's profile.
  ///
  /// Creates the user record on first call if it doesn't exist on the server.
  Future<User> getProfile() async {
    final data = await _client.get('/users/me');
    return User.fromJson(data);
  }

  /// Update the user's display name and/or preferences.
  ///
  /// Only the fields provided (non-null) are sent to the server.
  Future<User> updateProfile({
    String? displayName,
    Map<String, dynamic>? preferences,
  }) async {
    final body = <String, dynamic>{};
    if (displayName != null) body['display_name'] = displayName;
    if (preferences != null) body['preferences'] = preferences;

    final data = await _client.patch('/users/me', body: body);
    return User.fromJson(data);
  }

  /// Delete the authenticated user's account permanently.
  Future<void> deleteAccount() async {
    await _client.delete('/users/me');
  }
}
