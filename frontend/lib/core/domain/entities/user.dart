/// User data model — corresponds to the backend User entity.
///
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// A registered Dramatix user's application-level profile.
class User {
  final String userId;
  final String email;
  final String displayName;
  final Map<String, dynamic> preferences;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime lastActiveAt;

  const User({
    required this.userId,
    required this.email,
    required this.displayName,
    this.preferences = const {},
    required this.createdAt,
    required this.updatedAt,
    required this.lastActiveAt,
  });

  /// Build a [User] from the API JSON response.
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      userId: json['user_id'] as String,
      email: json['email'] as String,
      displayName: json['display_name'] as String? ?? '',
      preferences: json['preferences'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['preferences'])
          : {},
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      lastActiveAt: DateTime.parse(json['last_active_at'] as String),
    );
  }

  /// Serialize to JSON for API requests.
  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'email': email,
      'display_name': displayName,
      'preferences': preferences,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'last_active_at': lastActiveAt.toIso8601String(),
    };
  }

  /// Create a copy with some fields replaced.
  User copyWith({
    String? userId,
    String? email,
    String? displayName,
    Map<String, dynamic>? preferences,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastActiveAt,
  }) {
    return User(
      userId: userId ?? this.userId,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      preferences: preferences ?? this.preferences,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  @override
  String toString() =>
      'User(userId: $userId, email: $email, displayName: $displayName)';
}
