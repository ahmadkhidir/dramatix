/// Story data model — corresponds to the backend Story entity.
///
/// A Story is a dialogue-driven video project owned by a User.
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// Lifecycle status of a story project.
enum StoryStatus {
  draft,
  planning,
  generating,
  completed,
  failed;

  /// Parse from API string value.
  static StoryStatus fromString(String value) {
    return StoryStatus.values.firstWhere(
      (s) => s.name == value,
      orElse: () => StoryStatus.draft,
    );
  }
}

/// A dialogue-driven video story project.
class Story {
  final String storyId;
  final String userId;
  final String title;
  final String premise;
  final String? genre;
  final String? audience;
  final String? dialogueStyle;
  final String modelSelection;
  final String aspectRatio;
  final String language;
  final StoryStatus status;
  final String? coverImageUrl;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Story({
    required this.storyId,
    required this.userId,
    required this.title,
    this.premise = '',
    this.genre,
    this.audience,
    this.dialogueStyle,
    this.modelSelection = 'Spotlight',
    this.aspectRatio = '9:16',
    this.language = 'en',
    this.status = StoryStatus.draft,
    this.coverImageUrl,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Build a [Story] from the API JSON response.
  factory Story.fromJson(Map<String, dynamic> json) {
    return Story(
      storyId: json['story_id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String? ?? '',
      premise: json['premise'] as String? ?? '',
      genre: json['genre'] as String?,
      audience: json['audience'] as String?,
      dialogueStyle: json['dialogue_style'] as String?,
      modelSelection: json['model_selection'] as String? ?? 'Spotlight',
      aspectRatio: json['aspect_ratio'] as String? ?? '9:16',
      language: json['language'] as String? ?? 'en',
      status: StoryStatus.fromString(json['status'] as String? ?? 'draft'),
      coverImageUrl: json['cover_image_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  /// Serialize to JSON for API requests.
  Map<String, dynamic> toJson() {
    return {
      'story_id': storyId,
      'user_id': userId,
      'title': title,
      'premise': premise,
      'genre': genre,
      'audience': audience,
      'dialogue_style': dialogueStyle,
      'model_selection': modelSelection,
      'aspect_ratio': aspectRatio,
      'language': language,
      'status': status.name,
      'cover_image_url': coverImageUrl,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create a copy with some fields replaced.
  Story copyWith({
    String? storyId,
    String? userId,
    String? title,
    String? premise,
    String? genre,
    String? audience,
    String? dialogueStyle,
    String? modelSelection,
    String? aspectRatio,
    String? language,
    StoryStatus? status,
    String? coverImageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Story(
      storyId: storyId ?? this.storyId,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      premise: premise ?? this.premise,
      genre: genre ?? this.genre,
      audience: audience ?? this.audience,
      dialogueStyle: dialogueStyle ?? this.dialogueStyle,
      modelSelection: modelSelection ?? this.modelSelection,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      language: language ?? this.language,
      status: status ?? this.status,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() =>
      'Story(storyId: $storyId, title: $title, status: ${status.name})';
}
