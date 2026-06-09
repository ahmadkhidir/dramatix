/// Scene data model — corresponds to the backend Scene entity.
///
/// A Scene belongs to a Story and defines the setting, characters present,
/// dialogue script, and transitions for a discrete section of the narrative.
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// A dialogue line within a scene's script.
class DialogueLine {
  final String speakerId;
  final String lineText;
  final String emotion;
  final int pauseBeforeMs;
  final int pauseAfterMs;
  final String intensity;

  const DialogueLine({
    required this.speakerId,
    required this.lineText,
    this.emotion = 'neutral',
    this.pauseBeforeMs = 0,
    this.pauseAfterMs = 0,
    this.intensity = 'medium',
  });

  factory DialogueLine.fromJson(Map<String, dynamic> json) {
    return DialogueLine(
      speakerId: json['speaker_id'] as String? ?? '',
      lineText: json['line_text'] as String? ?? '',
      emotion: json['emotion'] as String? ?? 'neutral',
      pauseBeforeMs: json['pause_before_ms'] as int? ?? 0,
      pauseAfterMs: json['pause_after_ms'] as int? ?? 0,
      intensity: json['intensity'] as String? ?? 'medium',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'speaker_id': speakerId,
      'line_text': lineText,
      'emotion': emotion,
      'pause_before_ms': pauseBeforeMs,
      'pause_after_ms': pauseAfterMs,
      'intensity': intensity,
    };
  }
}

/// A discrete scene within a Story, ordered by index.
class Scene {
  final String sceneId;
  final String storyId;
  final int index;
  final String? title;
  final Map<String, dynamic> setting;
  final String? mood;
  final List<String> charactersPresent;
  final String? primarySpeaker;
  final String? primaryListener;
  final List<DialogueLine> dialogueScript;
  final List<dynamic> actions;
  final String? transitionIn;
  final String? transitionOut;
  final int? estimatedDurationSec;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Scene({
    required this.sceneId,
    required this.storyId,
    required this.index,
    this.title,
    this.setting = const {},
    this.mood,
    this.charactersPresent = const [],
    this.primarySpeaker,
    this.primaryListener,
    this.dialogueScript = const [],
    this.actions = const [],
    this.transitionIn,
    this.transitionOut,
    this.estimatedDurationSec,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Build a [Scene] from the API JSON response.
  factory Scene.fromJson(Map<String, dynamic> json) {
    return Scene(
      sceneId: json['scene_id'] as String,
      storyId: json['story_id'] as String,
      index: json['index'] as int? ?? 0,
      title: json['title'] as String?,
      setting:
          (json['setting'] as Map<String, dynamic>?) ?? {},
      mood: json['mood'] as String?,
      charactersPresent: (json['characters_present'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      primarySpeaker: json['primary_speaker'] as String?,
      primaryListener: json['primary_listener'] as String?,
      dialogueScript: (json['dialogue_script'] as List<dynamic>?)
              ?.map((e) =>
                  DialogueLine.fromJson(e as Map<String, dynamic>),)
              .toList() ??
          [],
      actions: (json['actions'] as List<dynamic>?) ?? [],
      transitionIn: json['transition_in'] as String?,
      transitionOut: json['transition_out'] as String?,
      estimatedDurationSec: json['estimated_duration_sec'] as int?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  /// Serialize to JSON for API requests.
  Map<String, dynamic> toJson() {
    return {
      'scene_id': sceneId,
      'story_id': storyId,
      'index': index,
      'title': title,
      'setting': setting,
      'mood': mood,
      'characters_present': charactersPresent,
      'primary_speaker': primarySpeaker,
      'primary_listener': primaryListener,
      'dialogue_script':
          dialogueScript.map((d) => d.toJson()).toList(),
      'actions': actions,
      'transition_in': transitionIn,
      'transition_out': transitionOut,
      'estimated_duration_sec': estimatedDurationSec,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create a copy with some fields replaced.
  Scene copyWith({
    String? sceneId,
    String? storyId,
    int? index,
    String? title,
    Map<String, dynamic>? setting,
    String? mood,
    List<String>? charactersPresent,
    String? primarySpeaker,
    String? primaryListener,
    List<DialogueLine>? dialogueScript,
    List<dynamic>? actions,
    String? transitionIn,
    String? transitionOut,
    int? estimatedDurationSec,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Scene(
      sceneId: sceneId ?? this.sceneId,
      storyId: storyId ?? this.storyId,
      index: index ?? this.index,
      title: title ?? this.title,
      setting: setting ?? this.setting,
      mood: mood ?? this.mood,
      charactersPresent: charactersPresent ?? this.charactersPresent,
      primarySpeaker: primarySpeaker ?? this.primarySpeaker,
      primaryListener: primaryListener ?? this.primaryListener,
      dialogueScript: dialogueScript ?? this.dialogueScript,
      actions: actions ?? this.actions,
      transitionIn: transitionIn ?? this.transitionIn,
      transitionOut: transitionOut ?? this.transitionOut,
      estimatedDurationSec:
          estimatedDurationSec ?? this.estimatedDurationSec,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Format the scene's setting as a human-readable string.
  String get settingSummary {
    final loc = setting['location'] as String? ?? '';
    final time = setting['time'] as String? ?? '';
    if (loc.isEmpty && time.isEmpty) return '';
    if (loc.isEmpty) return time;
    if (time.isEmpty) return loc;
    return '$loc · $time';
  }

  @override
  String toString() =>
      'Scene(sceneId: $sceneId, index: $index, title: $title)';
}
