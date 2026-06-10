/// Character data model — corresponds to the backend Character entity.
///
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// Type of character reference image.
enum RefImageType {
  portrait('portrait'),
  fullBody('full_body'),
  expressionSheet('expression_sheet'),
  actionPose('action_pose');

  final String value;
  const RefImageType(this.value);

  /// Parse from API string value.
  static RefImageType fromString(String value) {
    return RefImageType.values.firstWhere(
      (t) => t.value == value,
      orElse: () => RefImageType.portrait,
    );
  }
}

/// How the reference image was sourced.
enum RefGeneratedBy {
  userUploaded('user_uploaded'),
  systemGenerated('system_generated');

  final String value;
  const RefGeneratedBy(this.value);

  /// Parse from API string value.
  static RefGeneratedBy fromString(String value) {
    return RefGeneratedBy.values.firstWhere(
      (g) => g.value == value,
      orElse: () => RefGeneratedBy.userUploaded,
    );
  }
}

/// A reference image for a character, used to anchor visual consistency
/// during AI generation. Max 3 per character.
class CharacterRef {
  final String refId;
  final String characterId;
  final String imageUrl;
  final RefImageType imageType;
  final RefGeneratedBy generatedBy;
  final DateTime createdAt;

  const CharacterRef({
    required this.refId,
    required this.characterId,
    required this.imageUrl,
    this.imageType = RefImageType.portrait,
    this.generatedBy = RefGeneratedBy.userUploaded,
    required this.createdAt,
  });

  factory CharacterRef.fromJson(Map<String, dynamic> json) {
    return CharacterRef(
      refId: json['ref_id'] as String,
      characterId: json['character_id'] as String,
      imageUrl: json['image_url'] as String? ?? '',
      imageType: RefImageType.fromString(json['image_type'] as String? ?? ''),
      generatedBy:
          RefGeneratedBy.fromString(json['generated_by'] as String? ?? ''),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'ref_id': refId,
        'character_id': characterId,
        'image_url': imageUrl,
        'image_type': imageType.value,
        'generated_by': generatedBy.value,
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
  final String? visualDescription;
  final String? voiceDescription;
  final List<String> personalityTraits;
  final List<Map<String, dynamic>> relationships;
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
    this.visualDescription,
    this.voiceDescription,
    this.personalityTraits = const [],
    this.relationships = const [],
    this.isCastMember = false,
    required this.createdAt,
    required this.updatedAt,
    this.referenceImages = const [],
  });

  factory Character.fromJson(Map<String, dynamic> json) {
    final refs = (json['reference_images'] as List<dynamic>?)
            ?.map(
                  (r) => CharacterRef.fromJson(r as Map<String, dynamic>),
                )
                .toList() ??
        [];

    return Character(
      characterId: json['character_id'] as String,
      userId: json['user_id'] as String,
      storyId: json['story_id'] as String?,
      name: json['name'] as String? ?? '',
      role: json['role'] as String?,
      visualDescription: json['visual_description'] as String?,
      voiceDescription: json['voice_description'] as String?,
      personalityTraits:
          (json['personality_traits'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
      relationships: (json['relationships'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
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
        'visual_description': visualDescription,
        'voice_description': voiceDescription,
        'personality_traits': personalityTraits,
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
    String? visualDescription,
    String? voiceDescription,
    List<String>? personalityTraits,
    List<Map<String, dynamic>>? relationships,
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
      visualDescription: visualDescription ?? this.visualDescription,
      voiceDescription: voiceDescription ?? this.voiceDescription,
      personalityTraits: personalityTraits ?? this.personalityTraits,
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
