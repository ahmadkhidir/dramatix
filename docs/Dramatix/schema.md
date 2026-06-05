# Dramatix Schema

This document defines the data model for Dramatix, including core entities, relationships, and field definitions. The schema supports a two-stage video generation pipeline (scene image → video) with multi-character continuity, model abstraction, and dialogue-driven storytelling.

## Core Entities

### User
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/user.schema.json",
  "title": "User",
  "type": "object",
  "description": "Stores account details and user preferences.",
  "properties": {
    "userId": { "type": "string", "description": "Unique user identifier." },
    "email": { "type": "string", "format": "email", "description": "User email address." },
    "displayName": { "type": "string", "description": "Display name for the user." },
    "createdAt": { "type": "string", "format": "date-time", "description": "Account creation timestamp." },
    "preferences": {
      "type": "object",
      "description": "User-specific settings and preferences.",
      "properties": {
        "defaultModel": { "type": "string", "description": "Default model selection (Spotlight, Limelight, etc.)." },
        "defaultAspectRatio": { "type": "string", "enum": ["9:16", "16:9", "1:1"], "description": "Default video aspect ratio." },
        "defaultDialogueStyle": { "type": "string", "description": "Preferred dialogue style." },
        "notificationSettings": {
          "type": "object",
          "properties": {
            "emailNotifications": { "type": "boolean" },
            "inAppNotifications": { "type": "boolean" }
          }
        }
      }
    },
    "lastActiveAt": { "type": "string", "format": "date-time", "description": "Last activity timestamp." }
  },
  "required": ["userId", "email", "displayName", "createdAt"]
}
```

### Story
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/story.schema.json",
  "title": "Story",
  "type": "object",
  "description": "A user-created dialogue-driven video story project.",
  "properties": {
    "storyId": { "type": "string", "description": "Unique story identifier." },
    "userId": { "type": "string", "description": "Owner user identifier." },
    "title": { "type": "string", "description": "Story title." },
    "premise": { "type": "string", "description": "High-level story premise or concept." },
    "genre": { "type": "string", "description": "Story genre (e.g., drama, comedy, sci-fi)." },
    "audience": { "type": "string", "description": "Intended audience (e.g., kids, teens, adults)." },
    "dialogueStyle": {
      "type": "string",
      "description": "Overall conversational style.",
      "enum": ["casual_banter", "dramatic", "comedic", "formal", "tense", "heartfelt", "educational"]
    },
    "modelSelection": {
      "type": "string",
      "description": "User-selected model label (Spotlight, Limelight, etc.).",
      "default": "Spotlight"
    },
    "aspectRatio": {
      "type": "string",
      "enum": ["9:16", "16:9", "1:1"],
      "description": "Video aspect ratio for generation."
    },
    "language": { "type": "string", "description": "Primary language for dialogue.", "default": "en" },
    "status": {
      "type": "string",
      "enum": ["draft", "planning", "generating", "completed", "failed"],
      "description": "Story lifecycle status."
    },
    "createdAt": { "type": "string", "format": "date-time", "description": "Story creation timestamp." },
    "updatedAt": { "type": "string", "format": "date-time", "description": "Last updated timestamp." }
  },
  "required": ["storyId", "userId", "title", "premise", "createdAt", "updatedAt"]
}
```

### Character
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/character.schema.json",
  "title": "Character",
  "type": "object",
  "description": "A character profile with visual, voice, and personality attributes used across scenes for consistent generation.",
  "properties": {
    "characterId": { "type": "string", "description": "Unique character identifier." },
    "userId": { "type": "string", "description": "Owner user identifier (for cast library)." },
    "storyId": { "type": "string", "description": "Associated story identifier (null if cast library character)." },
    "name": { "type": "string", "description": "Character name." },
    "role": { "type": "string", "description": "Narrative role (protagonist, antagonist, supporting, etc.)." },
    "visualAttributes": {
      "type": "object",
      "description": "Visual description for generation consistency.",
      "properties": {
        "appearance": { "type": "string", "description": "Detailed physical description (age, build, hair, eyes, distinguishing features)." },
        "style": { "type": "string", "description": "Clothing style, era, aesthetic." },
        "defaultExpression": { "type": "string", "description": "Default facial expression at rest." },
        "bodyLanguage": { "type": "string", "description": "Characteristic posture, gestures, movement style." }
      },
      "required": ["appearance"]
    },
    "voiceAttributes": {
      "type": "object",
      "description": "Voice profile for dialogue generation.",
      "properties": {
        "tone": { "type": "string", "description": "Voice tone (warm, sharp, gravelly, smooth, etc.)." },
        "accent": { "type": "string", "description": "Accent or dialect." },
        "pitch": { "type": "string", "description": "Vocal pitch range (low, medium, high)." },
        "pace": { "type": "string", "description": "Speaking pace (slow, moderate, fast, varied)." },
        "emotionalRange": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Emotions this character can express vocally (angry, joyful, sad, sarcastic, etc.)."
        }
      },
      "required": ["tone", "pitch", "pace"]
    },
    "personalityTraits": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Key personality traits (confident, anxious, witty, stoic, etc.)."
    },
    "speechPatterns": {
      "type": "object",
      "description": "Dialogue quirks and speaking habits.",
      "properties": {
        "catchphrases": { "type": "array", "items": { "type": "string" }, "description": "Recurring phrases or verbal tics." },
        "sentenceStyle": { "type": "string", "description": "Speech style (terse, verbose, formal, slang-heavy, etc.)." },
        "interruptions": { "type": "boolean", "description": "Tendency to interrupt other speakers." }
      }
    },
    "relationships": {
      "type": "array",
      "description": "Relationships to other characters.",
      "items": {
        "type": "object",
        "properties": {
          "targetCharacterId": { "type": "string", "description": "The related character." },
          "relationshipType": { "type": "string", "description": "Relationship type (friend, rival, parent, boss, etc.)." },
          "dynamic": { "type": "string", "description": "Current dynamic (close, strained, professional, etc.)." }
        },
        "required": ["targetCharacterId", "relationshipType"]
      }
    },
    "referenceImages": {
      "type": "array",
      "description": "Canonical reference images used across generations.",
      "items": { "$ref": "https://dramatix.com/schemas/character-ref.schema.json" }
    },
    "isCastMember": { "type": "boolean", "description": "Whether this character is saved to the user's cast library.", "default": false },
    "createdAt": { "type": "string", "format": "date-time", "description": "Character creation timestamp." },
    "updatedAt": { "type": "string", "format": "date-time", "description": "Last update timestamp." }
  },
  "required": ["characterId", "name", "visualAttributes", "voiceAttributes", "personalityTraits", "createdAt"]
}
```

### CharacterRef
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/character-ref.schema.json",
  "title": "CharacterRef",
  "type": "object",
  "description": "A reference image for a character used as a visual anchor during generation.",
  "properties": {
    "refId": { "type": "string", "description": "Unique reference image identifier." },
    "characterId": { "type": "string", "description": "Associated character identifier." },
    "imageUrl": { "type": "string", "format": "uri", "description": "URL to the reference image." },
    "imageType": {
      "type": "string",
      "enum": ["portrait", "full_body", "expression_sheet", "action_pose"],
      "description": "Type of reference image."
    },
    "generatedBy": {
      "type": "string",
      "enum": ["user_uploaded", "system_generated"],
      "description": "Origin of the reference image."
    },
    "createdAt": { "type": "string", "format": "date-time", "description": "Image creation timestamp." }
  },
  "required": ["refId", "characterId", "imageUrl", "imageType"]
}
```

### Scene
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/scene.schema.json",
  "title": "Scene",
  "type": "object",
  "description": "Defines a story scene — setting, characters present, dialogue, and emotional context for generation.",
  "properties": {
    "sceneId": { "type": "string", "description": "Unique scene identifier." },
    "storyId": { "type": "string", "description": "Associated story identifier." },
    "index": { "type": "integer", "description": "Scene order in the story (0-based)." },
    "title": { "type": "string", "description": "Optional scene title." },
    "setting": {
      "type": "object",
      "description": "Scene location and atmosphere.",
      "properties": {
        "location": { "type": "string", "description": "Location description." },
        "timeOfDay": { "type": "string", "description": "Time of day (morning, afternoon, evening, night)." },
        "lighting": { "type": "string", "description": "Lighting description (bright, dim, warm, cold, dramatic, etc.)." },
        "atmosphere": { "type": "string", "description": "Atmospheric description (tense, calm, chaotic, intimate, etc.)." }
      },
      "required": ["location"]
    },
    "mood": { "type": "string", "description": "Overall emotional mood of the scene." },
    "charactersPresent": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Character IDs of all characters in this scene."
    },
    "primarySpeaker": { "type": "string", "description": "Character ID of the main speaker." },
    "primaryListener": { "type": "string", "description": "Character ID of the primary listener/reactor." },
    "dialogueScript": {
      "type": "array",
      "description": "Ordered dialogue lines for the scene.",
      "items": {
        "$ref": "#/definitions/DialogueLine"
      }
    },
    "actions": {
      "type": "array",
      "description": "Non-dialogue actions occurring in the scene.",
      "items": {
        "$ref": "#/definitions/SceneAction"
      }
    },
    "transitionIn": { "type": "string", "description": "How the scene begins (cut, fade, continuation from previous)." },
    "transitionOut": { "type": "string", "description": "How the scene ends (cut, fade, lead into next)." },
    "estimatedDurationSec": { "type": "integer", "description": "Estimated scene duration in seconds." },
    "createdAt": { "type": "string", "format": "date-time" },
    "updatedAt": { "type": "string", "format": "date-time" }
  },
  "required": ["sceneId", "storyId", "index", "setting", "charactersPresent", "dialogueScript", "createdAt"],
  "definitions": {
    "DialogueLine": {
      "type": "object",
      "description": "A single line of dialogue spoken by a character.",
      "properties": {
        "lineId": { "type": "string", "description": "Unique line identifier." },
        "characterId": { "type": "string", "description": "Character speaking this line." },
        "text": { "type": "string", "description": "The spoken dialogue text." },
        "emotion": { "type": "string", "description": "Emotional delivery (angry, happy, sad, sarcastic, fearful, etc.)." },
        "intensity": { "type": "string", "enum": ["low", "medium", "high"], "description": "Emotional intensity of delivery." },
        "action": { "type": "string", "description": "Accompanying physical action during this line." },
        "pauseBeforeMs": { "type": "integer", "description": "Pause before this line in milliseconds." },
        "pauseAfterMs": { "type": "integer", "description": "Pause after this line in milliseconds." }
      },
      "required": ["lineId", "characterId", "text"]
    },
    "SceneAction": {
      "type": "object",
      "description": "A non-dialogue action in the scene.",
      "properties": {
        "actionId": { "type": "string" },
        "characterId": { "type": "string", "description": "Character performing the action (null for environmental actions)." },
        "description": { "type": "string", "description": "Action description." },
        "afterLineId": { "type": "string", "description": "Dialogue line after which this action occurs." }
      },
      "required": ["actionId", "description"]
    }
  }
}
```

### Segment
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/segment.schema.json",
  "title": "Segment",
  "type": "object",
  "description": "A generation unit that ties a scene to its two-stage generation prompts, outputs, and status.",
  "properties": {
    "segmentId": { "type": "string", "description": "Unique segment identifier." },
    "storyId": { "type": "string", "description": "Associated story identifier." },
    "sceneId": { "type": "string", "description": "Associated scene identifier." },
    "index": { "type": "integer", "description": "Segment order in the story." },
    "stage1Prompt": {
      "type": "object",
      "description": "Structured prompt for Stage 1 (scene image generation).",
      "properties": {
        "promptText": { "type": "string", "description": "The assembled prompt string sent to the image model." },
        "contextSummary": { "type": "string", "description": "Continuity context snippet included in the prompt." },
        "modelUsed": { "type": "string", "description": "Model label used for this stage." },
        "generatedAt": { "type": "string", "format": "date-time" }
      }
    },
    "stage2Prompt": {
      "type": "object",
      "description": "Structured prompt for Stage 2 (video generation).",
      "properties": {
        "promptText": { "type": "string", "description": "The assembled prompt string sent to the video model." },
        "contextSummary": { "type": "string", "description": "Continuity context snippet included in the prompt." },
        "modelUsed": { "type": "string", "description": "Model label used for this stage." },
        "referenceImageUrls": {
          "type": "array",
          "items": { "type": "string", "format": "uri" },
          "maxItems": 3,
          "description": "Reference images passed: scene image + up to 2 character refs."
        },
        "generatedAt": { "type": "string", "format": "date-time" }
      }
    },
    "status": {
      "type": "string",
      "enum": ["pending", "stage1_running", "stage1_completed", "stage2_running", "completed", "failed", "user_review"],
      "description": "Current segment generation status."
    },
    "stage1RetryCount": { "type": "integer", "description": "Number of Stage 1 regeneration attempts.", "default": 0 },
    "stage2RetryCount": { "type": "integer", "description": "Number of Stage 2 regeneration attempts.", "default": 0 },
    "createdAt": { "type": "string", "format": "date-time" },
    "updatedAt": { "type": "string", "format": "date-time" }
  },
  "required": ["segmentId", "storyId", "sceneId", "index", "status", "createdAt"]
}
```

### SceneImage
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/scene-image.schema.json",
  "title": "SceneImage",
  "type": "object",
  "description": "Stage 1 output — a generated scene frame that anchors the full visual context for video generation.",
  "properties": {
    "imageId": { "type": "string", "description": "Unique scene image identifier." },
    "segmentId": { "type": "string", "description": "Associated segment identifier." },
    "storyId": { "type": "string", "description": "Associated story identifier." },
    "imageUrl": { "type": "string", "format": "uri", "description": "URL to the generated scene image." },
    "thumbnailUrl": { "type": "string", "format": "uri", "description": "Thumbnail version for preview." },
    "width": { "type": "integer", "description": "Image width in pixels." },
    "height": { "type": "integer", "description": "Image height in pixels." },
    "modelUsed": { "type": "string", "description": "Model label used for generation." },
    "providerUsed": { "type": "string", "description": "Actual provider behind the model label (internal tracking)." },
    "promptUsed": { "type": "string", "description": "The prompt that produced this image (for debugging)." },
    "generationTimeMs": { "type": "integer", "description": "Time taken to generate this image." },
    "generatedAt": { "type": "string", "format": "date-time", "description": "Generation timestamp." }
  },
  "required": ["imageId", "segmentId", "storyId", "imageUrl", "modelUsed", "generatedAt"]
}
```

### SegmentVideo
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/segment-video.schema.json",
  "title": "SegmentVideo",
  "type": "object",
  "description": "Stage 2 output — a generated video segment with animated characters, dialogue audio, and lip-sync.",
  "properties": {
    "videoId": { "type": "string", "description": "Unique video identifier." },
    "segmentId": { "type": "string", "description": "Associated segment identifier." },
    "storyId": { "type": "string", "description": "Associated story identifier." },
    "videoUrl": { "type": "string", "format": "uri", "description": "URL to the generated video file." },
    "thumbnailUrl": { "type": "string", "format": "uri", "description": "Video thumbnail for preview." },
    "durationMs": { "type": "integer", "description": "Video duration in milliseconds." },
    "width": { "type": "integer", "description": "Video width in pixels." },
    "height": { "type": "integer", "description": "Video height in pixels." },
    "fps": { "type": "integer", "description": "Frames per second." },
    "fileSizeBytes": { "type": "integer", "description": "Video file size in bytes." },
    "modelUsed": { "type": "string", "description": "Model label used for generation." },
    "providerUsed": { "type": "string", "description": "Actual provider behind the model label (internal tracking)." },
    "qualityScore": {
      "type": "number",
      "minimum": 0,
      "maximum": 1,
      "description": "Automated quality score (0-1) from the validator."
    },
    "generationTimeMs": { "type": "integer", "description": "Time taken to generate this video." },
    "generatedAt": { "type": "string", "format": "date-time", "description": "Generation timestamp." }
  },
  "required": ["videoId", "segmentId", "storyId", "videoUrl", "durationMs", "modelUsed", "generatedAt"]
}
```

### ContinuityState
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/continuity-state.schema.json",
  "title": "ContinuityState",
  "type": "object",
  "description": "Persistent continuity state for a story — tracks character conditions, emotional arcs, and the scene image chain across segments.",
  "properties": {
    "stateId": { "type": "string", "description": "Unique state identifier." },
    "storyId": { "type": "string", "description": "Associated story identifier." },
    "lastSegmentIndex": { "type": "integer", "description": "Index of the most recently completed segment." },
    "lastSceneImageUrl": {
      "type": "string",
      "format": "uri",
      "description": "URL of the most recent scene image, fed into the next segment's Stage 1. Cached here for fast access during generation — the canonical source is the SceneImage record referenced by lastSceneImageId."
    },
    "lastSceneImageId": { "type": "string", "description": "ID of the most recent scene image (canonical reference). Used for lookups and audit trails." },
    "emotionalState": {
      "type": "string",
      "description": "Current emotional state at the end of the last segment (tense, calm, joyful, melancholic, etc.)."
    },
    "lastSpeaker": { "type": "string", "description": "Character ID of the last character who spoke." },
    "lastAction": { "type": "string", "description": "Summary of the last significant action that occurred." },
    "nextSceneHint": {
      "type": "string",
      "description": "Preview of what the next scene entails — passed as generation context."
    },
    "characterStates": {
      "type": "array",
      "description": "Per-character state tracking.",
      "items": {
        "$ref": "#/definitions/CharacterStateEntry"
      }
    },
    "emotionalTimeline": {
      "type": "array",
      "description": "Mapped emotional arc across segments.",
      "items": {
        "$ref": "#/definitions/EmotionalTimelineEntry"
      }
    },
    "plotSummary": {
      "type": "string",
      "description": "Concise running summary of the story so far — for context injection."
    },
    "updatedAt": { "type": "string", "format": "date-time", "description": "Last update timestamp." }
  },
  "required": ["stateId", "storyId", "lastSegmentIndex", "updatedAt"],
  "definitions": {
    "CharacterStateEntry": {
      "type": "object",
      "description": "Current state of a character for continuity tracking.",
      "properties": {
        "characterId": { "type": "string", "description": "Character identifier." },
        "currentEmotion": { "type": "string", "description": "Character's current emotional state." },
        "physicalPosition": { "type": "string", "description": "Where the character is at the end of this segment." },
        "lastAction": { "type": "string", "description": "Character's last performed action." },
        "relationshipUpdates": {
          "type": "array",
          "description": "Any relationship changes that occurred in this segment.",
          "items": {
            "type": "object",
            "properties": {
              "targetCharacterId": { "type": "string" },
              "newDynamic": { "type": "string" }
            }
          }
        }
      },
      "required": ["characterId"]
    },
    "EmotionalTimelineEntry": {
      "type": "object",
      "description": "Emotional tone marker for a specific segment.",
      "properties": {
        "segmentIndex": { "type": "integer", "description": "Segment index this entry refers to." },
        "tone": { "type": "string", "description": "Emotional tone at this point." },
        "intensity": { "type": "integer", "minimum": 1, "maximum": 10, "description": "Emotional intensity (1-10)." }
      },
      "required": ["segmentIndex", "tone"]
    }
  }
}
```

### GenerationJob
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/generation-job.schema.json",
  "title": "GenerationJob",
  "type": "object",
  "description": "Tracks an individual generation task through the pipeline — one job per stage per segment.",
  "properties": {
    "jobId": { "type": "string", "description": "Unique job identifier." },
    "segmentId": { "type": "string", "description": "Associated segment identifier." },
    "storyId": { "type": "string", "description": "Associated story identifier." },
    "stage": {
      "type": "string",
      "enum": ["stage1", "stage2"],
      "description": "Which generation stage this job represents."
    },
    "modelLabel": { "type": "string", "description": "User-facing model label (Spotlight, Limelight, etc.)." },
    "provider": { "type": "string", "description": "Actual AI provider used (Kling, Veo, etc.)." },
    "providerModelId": { "type": "string", "description": "Provider-specific model identifier." },
    "status": {
      "type": "string",
      "enum": ["queued", "running", "completed", "failed", "cancelled"],
      "description": "Current job status."
    },
    "attempt": { "type": "integer", "description": "Retry attempt number (0 = first attempt).", "default": 0 },
    "parameters": { "type": "object", "description": "Full generation parameters sent to the provider." },
    "result": { "type": "object", "description": "Generation result metadata (asset URLs, timing, etc.)." },
    "error": { "type": "string", "description": "Error message if the job failed." },
    "costEstimate": { "type": "number", "description": "Estimated cost for this generation call." },
    "requestedAt": { "type": "string", "format": "date-time", "description": "Job request timestamp." },
    "startedAt": { "type": "string", "format": "date-time", "description": "Job start timestamp." },
    "completedAt": { "type": "string", "format": "date-time", "description": "Job completion timestamp." }
  },
  "required": ["jobId", "segmentId", "storyId", "stage", "modelLabel", "status", "requestedAt"]
}
```

### ModelProvider
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schemas/model-provider.schema.json",
  "title": "ModelProvider",
  "type": "object",
  "description": "Registered model configuration — maps user-facing model labels to actual AI providers and their capabilities.",
  "properties": {
    "providerId": { "type": "string", "description": "Unique provider configuration identifier." },
    "modelLabel": { "type": "string", "description": "User-facing model name (Spotlight, Limelight, etc.)." },
    "providerName": { "type": "string", "description": "Actual AI provider (Kling, Veo, Sora, etc.)." },
    "providerModelId": { "type": "string", "description": "Provider-specific model version identifier." },
    "stage": {
      "type": "string",
      "enum": ["stage1", "stage2", "both"],
      "description": "Which stage(s) this model handles."
    },
    "capabilityDescriptors": {
      "type": "array",
      "items": { "type": "string" },
      "description": "User-facing capability descriptions (e.g., 'Best for expressive faces', 'Fast generation')."
    },
    "adapterConfig": {
      "type": "object",
      "description": "Provider-specific adapter configuration.",
      "properties": {
        "apiEndpoint": { "type": "string", "format": "uri", "description": "Provider API endpoint." },
        "maxReferenceImages": { "type": "integer", "description": "Maximum reference images accepted.", "default": 3 },
        "maxDurationSec": { "type": "integer", "description": "Maximum video duration this model supports." },
        "supportedAspectRatios": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Supported aspect ratios."
        },
        "promptMaxLength": { "type": "integer", "description": "Maximum prompt length in characters." },
        "estimatedLatencySec": { "type": "integer", "description": "Estimated generation latency." },
        "costPerGeneration": { "type": "number", "description": "Estimated cost per generation call." }
      }
    },
    "fallbackProviderId": { "type": "string", "description": "Fallback provider if this one is unavailable." },
    "isActive": { "type": "boolean", "description": "Whether this model is currently available.", "default": true },
    "createdAt": { "type": "string", "format": "date-time" },
    "updatedAt": { "type": "string", "format": "date-time" }
  },
  "required": ["providerId", "modelLabel", "providerName", "stage", "isActive", "createdAt"]
}
```

## Data Relationships

```mermaid
erDiagram
    User ||--o{ Story : "creates"
    Story ||--o{ Character : "has cast"
    Story ||--o{ Scene : "contains"
    Story ||--|| ContinuityState : "tracks state"
    User ||--o{ Character : "cast library"
    Character ||--o{ CharacterRef : "reference images"
    Scene ||--|| Segment : "generates"
    Segment ||--o| SceneImage : "stage1 output"
    Segment ||--o| SegmentVideo : "stage2 output"
    Segment ||--o{ GenerationJob : "tracks jobs"
    GenerationJob }o--|| ModelProvider : "uses"
    SceneImage ||--o| ContinuityState : "anchors continuity"
```

- **User** owns many **Story** records. A User also has a cast library of reusable **Character** records.
- **Story** contains multiple **Character** (cast), **Scene**, and exactly one **ContinuityState**.
- **Character** has multiple **CharacterRef** images for visual anchoring.
- **Scene** defines the creative intent; one **Segment** is created per scene for generation.
- **Segment** produces one **SceneImage** (Stage 1) and one **SegmentVideo** (Stage 2).
- **Segment** spawns multiple **GenerationJob** records (one per stage, per attempt).
- **GenerationJob** references a **ModelProvider** to know which adapter and API to use.
- **ContinuityState** references the latest **SceneImage** to feed into the next segment's Stage 1.
- The scene image chain flows: SceneImage(N) → ContinuityState → Scene(N+1) → SceneImage(N+1).

## Storage Design

Dramatix uses a serverless-first storage architecture matching the technology stack defined in [Architecture](architecture.md#technology-stack):

| Entity Group | Storage | Rationale |
|-------------|---------|-----------|
| **Users, Stories, Characters, Scenes, Segments, GenerationJobs, ModelProviders** | **Amazon DynamoDB** | Serverless NoSQL — single-table design with GSIs for access patterns. No connection pooling, on-demand capacity, scales to zero. Primary keys use composite keys (`PK` = entity type + ID, `SK` for sorting/relations). |
| **ContinuityState** | **Amazon ElastiCache (Redis)** or **DynamoDB DAX** | Fast read/write per segment generation cycle. Serialized JSON. DAX provides microsecond latency with DynamoDB compatibility if preferred over Redis. |
| **Scene Images, Segment Videos, Character Refs, Exports** | **Cloudflare R2** | S3-compatible object store with **zero egress fees** — critical for video delivery economics. Built-in CDN for streaming. |

### Access Patterns (DynamoDB Single-Table Example)

| Access Pattern | Primary Key | Sort Key | GSI |
|---------------|-------------|----------|-----|
| Get user by ID | `USER#<userId>` | `PROFILE` | — |
| Get all stories for user | `USER#<userId>` | `STORY#<storyId>` | — |
| Get all scenes for story | `STORY#<storyId>` | `SCENE#<index>` | — |
| Get all segments for story | `STORY#<storyId>` | `SEGMENT#<index>` | — |
| Get segment by status | — | — | `GSI1`: status → segmentId |
| Get characters in cast library | `USER#<userId>` | `CHAR#<characterId>` | `GSI2`: isCastMember=true |
| Get generation jobs for segment | `SEGMENT#<segmentId>` | `JOB#<jobId>` | — |

## Summary
The schema separates:
- **Creative intent** (`Story`, `Character`, `Scene`) — what the user wants
- **Generation process** (`Segment`, `GenerationJob`) — how it's being built
- **Generated outputs** (`SceneImage`, `SegmentVideo`) — what was produced
- **Continuity bridge** (`ContinuityState`) — how segments connect
- **Infrastructure config** (`ModelProvider`) — how models are routed

This separation keeps the data model clean, testable, and ready to scale as new models, character attributes, and export formats are added.
