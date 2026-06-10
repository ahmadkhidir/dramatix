/// Scene data model — corresponds to the backend Scene entity.
///
/// A Scene belongs to a Story and defines the setting, characters present,
/// dialogue script, and transitions for a discrete section of the narrative.
/// See docs/Dramatix/schema.md for the canonical JSON Schema definition.
library;

/// How a scene begins or ends.
enum TransitionIn {
  cut('cut'),
  fadeIn('fade_in'),
  dissolve('dissolve'),
  wipe('wipe'),
  zoomIn('zoom_in'),
  irisIn('iris_in'),
  none('none');

  final String value;
  const TransitionIn(this.value);

  /// Parse from API string value.
  static TransitionIn fromString(String value) {
    return TransitionIn.values.firstWhere(
      (t) => t.value == value,
      orElse: () => TransitionIn.cut,
    );
  }
}

/// How a scene ends.
enum TransitionOut {
  cut('cut'),
  fadeOut('fade_out'),
  dissolve('dissolve'),
  wipe('wipe'),
  zoomOut('zoom_out'),
  irisOut('iris_out'),
  none('none');

  final String value;
  const TransitionOut(this.value);

  /// Parse from API string value.
  static TransitionOut fromString(String value) {
    return TransitionOut.values.firstWhere(
      (t) => t.value == value,
      orElse: () => TransitionOut.cut,
    );
  }
}

/// Emotional delivery annotation for a dialogue line.
enum DialogueEmotion {
  neutral,
  angry,
  sad,
  joyful,
  scared,
  sarcastic,
  surprised,
  thoughtful,
  tense,
  playful,
  serious,
  amused,
  confused,
  dismissive,
  pleading;

  /// Parse from API string value.
  static DialogueEmotion fromString(String value) {
    return DialogueEmotion.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DialogueEmotion.neutral,
    );
  }
}

/// Delivery intensity for a dialogue line.
enum DialogueIntensity {
  low,
  medium,
  high;

  /// Parse from API string value.
  static DialogueIntensity fromString(String value) {
    return DialogueIntensity.values.firstWhere(
      (i) => i.name == value,
      orElse: () => DialogueIntensity.medium,
    );
  }
}

/// A dialogue line within a scene's script.
class DialogueLine {
  final String speakerId;
  final String lineText;
  final DialogueEmotion emotion;
  final int pauseBeforeMs;
  final int pauseAfterMs;
  final DialogueIntensity intensity;

  const DialogueLine({
    required this.speakerId,
    required this.lineText,
    this.emotion = DialogueEmotion.neutral,
    this.pauseBeforeMs = 0,
    this.pauseAfterMs = 0,
    this.intensity = DialogueIntensity.medium,
  });

  factory DialogueLine.fromJson(Map<String, dynamic> json) {
    return DialogueLine(
      speakerId: json['speaker_id'] as String? ?? '',
      lineText: json['line_text'] as String? ?? '',
      emotion: DialogueEmotion.fromString(json['emotion'] as String? ?? ''),
      pauseBeforeMs: json['pause_before_ms'] as int? ?? 0,
      pauseAfterMs: json['pause_after_ms'] as int? ?? 0,
      intensity:
          DialogueIntensity.fromString(json['intensity'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'speaker_id': speakerId,
      'line_text': lineText,
      'emotion': emotion.name,
      'pause_before_ms': pauseBeforeMs,
      'pause_after_ms': pauseAfterMs,
      'intensity': intensity.name,
    };
  }
}

/// A discrete scene within a Story, ordered by index.
class Scene {
  final String sceneId;
  final String storyId;
  final int index;
  final String? title;
  final String? settingDescription;
  final String? mood;
  final List<String> charactersPresent;
  final String? primarySpeaker;
  final String? primaryListener;
  final List<DialogueLine> dialogueScript;
  final TransitionIn? transitionIn;
  final TransitionOut? transitionOut;
  final int? estimatedDurationSec;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Scene({
    required this.sceneId,
    required this.storyId,
    required this.index,
    this.title,
    this.settingDescription,
    this.mood,
    this.charactersPresent = const [],
    this.primarySpeaker,
    this.primaryListener,
    this.dialogueScript = const [],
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
      settingDescription: json['setting_description'] as String?,
      mood: json['mood'] as String?,
      charactersPresent: (json['characters_present'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      primarySpeaker: json['primary_speaker'] as String?,
      primaryListener: json['primary_listener'] as String?,
      dialogueScript: (json['dialogue_script'] as List<dynamic>?)
              ?.map(
                    (e) => DialogueLine.fromJson(e as Map<String, dynamic>),
                  )
                  .toList() ??
          [],
      transitionIn: json['transition_in'] != null
          ? TransitionIn.fromString(json['transition_in'] as String)
          : null,
      transitionOut: json['transition_out'] != null
          ? TransitionOut.fromString(json['transition_out'] as String)
          : null,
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
      'setting_description': settingDescription,
      'mood': mood,
      'characters_present': charactersPresent,
      'primary_speaker': primarySpeaker,
      'primary_listener': primaryListener,
      'dialogue_script':
          dialogueScript.map((d) => d.toJson()).toList(),
      'transition_in': transitionIn?.value,
      'transition_out': transitionOut?.value,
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
    String? settingDescription,
    String? mood,
    List<String>? charactersPresent,
    String? primarySpeaker,
    String? primaryListener,
    List<DialogueLine>? dialogueScript,
    TransitionIn? transitionIn,
    TransitionOut? transitionOut,
    int? estimatedDurationSec,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Scene(
      sceneId: sceneId ?? this.sceneId,
      storyId: storyId ?? this.storyId,
      index: index ?? this.index,
      title: title ?? this.title,
      settingDescription: settingDescription ?? this.settingDescription,
      mood: mood ?? this.mood,
      charactersPresent: charactersPresent ?? this.charactersPresent,
      primarySpeaker: primarySpeaker ?? this.primarySpeaker,
      primaryListener: primaryListener ?? this.primaryListener,
      dialogueScript: dialogueScript ?? this.dialogueScript,
      transitionIn: transitionIn ?? this.transitionIn,
      transitionOut: transitionOut ?? this.transitionOut,
      estimatedDurationSec:
          estimatedDurationSec ?? this.estimatedDurationSec,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Human-readable description of the scene's setting.
  String get settingSummary => settingDescription ?? '';

  @override
  String toString() =>
      'Scene(sceneId: $sceneId, index: $index, title: $title)';
}
