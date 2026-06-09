/// Character data model — corresponds to the backend Character entity.
///
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// A reference image for a character, used to anchor visual consistency
/// during AI generation. Max 1 per character.
class CharacterRef {
  final String refId;
  final String characterId;
  final String imageUrl;
  final String imageType;
  final String generatedBy;
  final DateTime createdAt;

  const CharacterRef({
    required this.refId,
    required this.characterId,
    required this.imageUrl,
    this.imageType = 'portrait',
    this.generatedBy = 'user_uploaded',
    required this.createdAt,
  });

  factory CharacterRef.fromJson(Map<String, dynamic> json) {
    return CharacterRef(
      refId: json['ref_id'] as String,
      characterId: json['character_id'] as String,
      imageUrl: json['image_url'] as String? ?? '',
      imageType: json['image_type'] as String? ?? 'portrait',
      generatedBy: json['generated_by'] as String? ?? 'user_uploaded',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'ref_id': refId,
        'character_id': characterId,
        'image_url': imageUrl,
        'image_type': imageType,
        'generated_by': generatedBy,
        'created_at': createdAt.toIso8601String(),
      };
}

/// A character profile with visual, voice, and personality attributes.
class Character {
  final String characterId;
  final String userId;
  final String? storyId;
  final String name;
  final String? role;
  final Map<String, dynamic> visualAttributes;
  final Map<String, dynamic> voiceAttributes;
  final List<String> personalityTraits;
  final Map<String, dynamic> speechPatterns;
  final List<dynamic> relationships;
  final bool isCastMember;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<CharacterRef> referenceImages;

  const Character({
    required this.characterId,
    required this.userId,
    this.storyId,
    required this.name,
    this.role,
    this.visualAttributes = const {},
    this.voiceAttributes = const {},
    this.personalityTraits = const [],
    this.speechPatterns = const {},
    this.relationships = const [],
    this.isCastMember = false,
    required this.createdAt,
    required this.updatedAt,
    this.referenceImages = const [],
  });

  factory Character.fromJson(Map<String, dynamic> json) {
    final refs = (json['reference_images'] as List<dynamic>?)
            ?.map((r) =>
                CharacterRef.fromJson(r as Map<String, dynamic>),)
            .toList() ??
        [];

    return Character(
      characterId: json['character_id'] as String,
      userId: json['user_id'] as String,
      storyId: json['story_id'] as String?,
      name: json['name'] as String? ?? '',
      role: json['role'] as String?,
      visualAttributes:
          json['visual_attributes'] as Map<String, dynamic>? ?? {},
      voiceAttributes:
          json['voice_attributes'] as Map<String, dynamic>? ?? {},
      personalityTraits:
          (json['personality_traits'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
      speechPatterns:
          json['speech_patterns'] as Map<String, dynamic>? ?? {},
      relationships: json['relationships'] as List<dynamic>? ?? [],
      isCastMember: json['is_cast_member'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      referenceImages: refs,
    );
  }

  Map<String, dynamic> toJson() => {
        'character_id': characterId,
        'user_id': userId,
        'story_id': storyId,
        'name': name,
        'role': role,
        'visual_attributes': visualAttributes,
        'voice_attributes': voiceAttributes,
        'personality_traits': personalityTraits,
        'speech_patterns': speechPatterns,
        'relationships': relationships,
        'is_cast_member': isCastMember,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'reference_images':
            referenceImages.map((r) => r.toJson()).toList(),
      };

  /// Create a copy with some fields replaced.
  Character copyWith({
    String? characterId,
    String? userId,
    String? storyId,
    String? name,
    String? role,
    Map<String, dynamic>? visualAttributes,
    Map<String, dynamic>? voiceAttributes,
    List<String>? personalityTraits,
    Map<String, dynamic>? speechPatterns,
    List<dynamic>? relationships,
    bool? isCastMember,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<CharacterRef>? referenceImages,
  }) {
    return Character(
      characterId: characterId ?? this.characterId,
      userId: userId ?? this.userId,
      storyId: storyId ?? this.storyId,
      name: name ?? this.name,
      role: role ?? this.role,
      visualAttributes: visualAttributes ?? this.visualAttributes,
      voiceAttributes: voiceAttributes ?? this.voiceAttributes,
      personalityTraits: personalityTraits ?? this.personalityTraits,
      speechPatterns: speechPatterns ?? this.speechPatterns,
      relationships: relationships ?? this.relationships,
      isCastMember: isCastMember ?? this.isCastMember,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      referenceImages: referenceImages ?? this.referenceImages,
    );
  }

  @override
  String toString() =>
      'Character(characterId: $characterId, name: $name, role: $role)';
}
