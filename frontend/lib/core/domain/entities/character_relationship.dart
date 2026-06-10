/// CharacterRelationship data model — a directional edge between two characters.
///
/// Defines the dynamic from one character's perspective toward another
/// within a story (e.g., "mentors", "secretly admires", "father and son").
///
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// A directional relationship between two characters within a story.
class CharacterRelationship {
  final String relationshipId;
  final String storyId;
  final String fromCharacterId;
  final String toCharacterId;
  final String description;
  final DateTime createdAt;
  final String? fromCharacterName;
  final String? toCharacterName;

  const CharacterRelationship({
    required this.relationshipId,
    required this.storyId,
    required this.fromCharacterId,
    required this.toCharacterId,
    required this.description,
    required this.createdAt,
    this.fromCharacterName,
    this.toCharacterName,
  });

  factory CharacterRelationship.fromJson(Map<String, dynamic> json) {
    return CharacterRelationship(
      relationshipId: json['relationship_id'] as String,
      storyId: json['story_id'] as String,
      fromCharacterId: json['from_character_id'] as String,
      toCharacterId: json['to_character_id'] as String,
      description: json['description'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
      fromCharacterName: json['from_character_name'] as String?,
      toCharacterName: json['to_character_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'relationship_id': relationshipId,
        'story_id': storyId,
        'from_character_id': fromCharacterId,
        'to_character_id': toCharacterId,
        'description': description,
        'created_at': createdAt.toIso8601String(),
      };

  @override
  String toString() =>
      'CharacterRelationship($fromCharacterName -> $toCharacterName: $description)';
}
