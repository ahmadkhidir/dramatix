# Dramatix Schema

This document defines the **Dramatix data model** using JSON Schema 2020-12. Each entity is specified with its properties, constraints, and relationships. For implementation details (PostgreSQL DDL, migrations, SQLModel), see [Architecture](architecture.md#data-model).

**Schema Version**: 4.0 — JSON Schema 2020-12  
**Last Updated**: 2026-06-10

---

## Overview

Dramatix's data model separates concerns into six layers:

| Layer | Entities | Purpose |
|-------|----------|---------|
| **Identity** | `User` | Authentication, preferences, account state |
| **Creative Intent** | `Story`, `Character`, `CharacterRef`, `CharacterRelationship`, `Scene` | What the user wants to create |
| **Generation Process** | `Segment`, `GenerationJob` | How content is being built |
| **Generated Outputs** | `SceneImage`, `SegmentVideo`, `Export` | What was produced |
| **Continuity Bridge** | `ContinuityState` | How segments connect across a story |
| **Infrastructure Config** | `ModelProvider` | How AI models are routed |
| **Business** | `CreditTransaction` | Credit balance and financial records |

```mermaid
erDiagram
    User ||--o{ Story : "creates"
    User ||--o{ CreditTransaction : "has balance"
    Story ||--o{ Character : "has cast"
    Story ||--o{ Scene : "contains"
    Story ||--|| ContinuityState : "tracks state"
    Story ||--o{ Export : "exports"
    Story ||--o{ CharacterRelationship : "scopes relationships"
    User ||--o{ Character : "cast library"
    Character ||--o{ CharacterRef : "reference images"
    Character ||--o{ CharacterRelationship : "from (subject)"
    Character ||--o{ CharacterRelationship : "to (target)"
    Scene ||--|| Segment : "generates"
    Segment ||--o| SceneImage : "stage1 output"
    Segment ||--o| SegmentVideo : "stage2 output"
    Segment ||--o{ GenerationJob : "tracks jobs"
    Segment ||--o{ CreditTransaction : "consumes credits"
    GenerationJob }o--|| ModelProvider : "uses"
    SceneImage ||--o| ContinuityState : "anchors continuity"
```

---

## Entity Definitions

### User

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/user.schema.json",
  "title": "User",
  "description": "A registered Dramatix user. Firebase Auth provides identity; this entity stores application-level profile and preferences.",
  "type": "object",
  "properties": {
    "user_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique user identifier"
    },
    "email": {
      "type": "string",
      "format": "email",
      "description": "User email address (unique, from auth provider)"
    },
    "display_name": {
      "type": "string",
      "maxLength": 100,
      "description": "Public display name"
    },
    "preferences": {
      "type": "object",
      "description": "User-level settings (theme, notifications, default language)",
      "properties": {
        "notifications_enabled": {
          "type": "boolean",
          "default": true,
          "description": "Whether push notifications are enabled"
        },
        "default_language": {
          "type": "string",
          "maxLength": 10,
          "default": "en",
          "description": "Default ISO language code for new stories"
        }
      }
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Account creation timestamp (UTC)"
    },
    "updated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last profile update timestamp (UTC)"
    },
    "last_active_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last user activity timestamp (UTC)"
    }
  },
  "required": ["user_id", "email", "display_name", "created_at"]
}
```

### Story

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/story.schema.json",
  "title": "Story",
  "description": "A dialogue-driven video story project. Owned by a User, contains Characters, Scenes, and a ContinuityState.",
  "type": "object",
  "properties": {
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique story identifier"
    },
    "user_id": {
      "type": "string",
      "format": "uuid",
      "description": "Owner of this story",
      "$ref": "user.schema.json"
    },
    "title": {
      "type": "string",
      "maxLength": 255,
      "description": "Story title"
    },
    "premise": {
      "type": "string",
      "maxLength": 10000,
      "description": "Story concept / premise text"
    },
    "genre": {
      "type": "string",
      "maxLength": 50,
      "description": "Story genre (Drama, Comedy, Adventure, etc.)"
    },
    "audience": {
      "type": "string",
      "enum": ["general", "kids", "teens", "adults"],
      "description": "Target audience for the story"
    },
    "model_selection": {
      "type": "string",
      "enum": ["spotlight", "limelight", "premiere"],
      "default": "spotlight",
      "description": "AI model tier selected for generation"
    },
    "aspect_ratio": {
      "type": "string",
      "enum": ["9:16", "16:9", "1:1"],
      "description": "Output video aspect ratio"
    },
    "language": {
      "type": "string",
      "maxLength": 10,
      "default": "en",
      "description": "ISO language code for dialogue"
    },
    "cover_image_url": {
      "type": ["string", "null"],
      "format": "uri",
      "description": "URL of the story cover image (R2/MinIO). User-uploaded, auto-generated, or defaults to the first scene image. Null until a cover is set or a scene image is generated."
    },
    "status": {
      "type": "string",
      "enum": ["draft", "planning", "generating", "completed", "failed"],
      "description": "Current lifecycle state"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Story creation timestamp (UTC)"
    },
    "updated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last modification timestamp (UTC)"
    }
  },
  "required": ["story_id", "user_id", "title", "premise", "model_selection", "language", "status", "created_at"]
}
```

### Character

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/character.schema.json",
  "title": "Character",
  "description": "A character profile with visual, voice, and personality attributes. Belongs to a User's cast library and optionally to a specific Story.",
  "type": "object",
  "properties": {
    "character_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique character identifier"
    },
    "user_id": {
      "type": "string",
      "format": "uuid",
      "description": "Owner of this character profile",
      "$ref": "user.schema.json"
    },
    "story_id": {
      "type": ["string", "null"],
      "format": "uuid",
      "description": "Story this character is cast in (null if only in cast library)",
      "$ref": "story.schema.json"
    },
    "name": {
      "type": "string",
      "maxLength": 100,
      "description": "Character name"
    },
    "role": {
      "type": "string",
      "maxLength": 50,
      "description": "Role descriptor (protagonist, antagonist, supporting, etc.)"
    },
    "visual_description": {
      "type": "string",
      "maxLength": 2000,
      "description": "Free-text description of appearance, age, style, clothing, body language"
    },
    "voice_description": {
      "type": "string",
      "maxLength": 2000,
      "description": "Free-text description of tone, accent, pitch, speaking pace, emotional range"
    },
    "personality_traits": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Key personality trait labels"
    },
    "is_cast_member": {
      "type": "boolean",
      "default": false,
      "description": "Whether this character is saved to the user's reusable cast library"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Character creation timestamp (UTC)"
    },
    "updated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last update timestamp (UTC)"
    }
  },
  "required": ["character_id", "user_id", "name", "is_cast_member", "created_at"]
}
```

### CharacterRef

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/character-ref.schema.json",
  "title": "CharacterRef",
  "description": "A reference image for a Character. Used to anchor visual consistency across generation. Max 3 per character.",
  "type": "object",
  "properties": {
    "ref_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique reference image identifier"
    },
    "character_id": {
      "type": "string",
      "format": "uuid",
      "description": "Character this reference image belongs to",
      "$ref": "character.schema.json"
    },
    "image_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "URL to the reference image in object storage"
    },
    "image_type": {
      "type": "string",
      "enum": ["portrait", "full_body", "expression_sheet", "action_pose"],
      "description": "Type of reference image"
    },
    "generated_by": {
      "type": "string",
      "enum": ["user_uploaded", "system_generated"],
      "description": "Whether the image was uploaded by the user or auto-generated"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Upload/generation timestamp (UTC)"
    }
  },
  "required": ["ref_id", "character_id", "image_url", "image_type", "generated_by", "created_at"]
}
```

### CharacterRelationship

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/character-relationship.schema.json",
  "title": "CharacterRelationship",
  "description": "A directional relationship between two characters within a story. Defines the dynamic (e.g., 'mentors', 'rivals', 'father and son') from the subject character's perspective toward the target character. Unique per (story, from_character, to_character) tuple.",
  "type": "object",
  "properties": {
    "relationship_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique relationship identifier"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Story this relationship belongs to (relationships are story-scoped)",
      "$ref": "story.schema.json"
    },
    "from_character_id": {
      "type": "string",
      "format": "uuid",
      "description": "Subject character — the one who holds this relationship perspective",
      "$ref": "character.schema.json"
    },
    "to_character_id": {
      "type": "string",
      "format": "uuid",
      "description": "Target character — the one the relationship is directed toward",
      "$ref": "character.schema.json"
    },
    "description": {
      "type": "string",
      "maxLength": 500,
      "description": "Free-text description of the dynamic (e.g., 'mentors', 'secretly admires', 'father and son')"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Relationship creation timestamp (UTC)"
    }
  },
  "required": ["relationship_id", "story_id", "from_character_id", "to_character_id", "description", "created_at"]
}
```

### Scene

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/scene.schema.json",
  "title": "Scene",
  "description": "A discrete scene within a Story, defined by setting, characters present, and dialogue script. Ordered by index within its story.",
  "type": "object",
  "properties": {
    "scene_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique scene identifier"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Parent story",
      "$ref": "story.schema.json"
    },
    "index": {
      "type": "integer",
      "minimum": 0,
      "description": "Scene order within the story (unique per story)"
    },
    "title": {
      "type": "string",
      "maxLength": 255,
      "description": "Optional scene title"
    },
    "setting_description": {
      "type": "string",
      "maxLength": 5000,
      "description": "Free-text description of location, time of day, lighting, atmosphere details"
    },
    "mood": {
      "type": "string",
      "maxLength": 100,
      "description": "Emotional tone of the scene"
    },
    "characters_present": {
      "type": "array",
      "items": { "type": "string", "format": "uuid" },
      "description": "UUIDs of characters appearing in this scene",
      "$ref": "character.schema.json"
    },
    "primary_speaker": {
      "type": ["string", "null"],
      "format": "uuid",
      "description": "Character with the most dialogue in this scene",
      "$ref": "character.schema.json"
    },
    "primary_listener": {
      "type": ["string", "null"],
      "format": "uuid",
      "description": "Character primarily being addressed",
      "$ref": "character.schema.json"
    },
    "dialogue_script": {
      "type": "array",
      "description": "Ordered dialogue lines with speaker, text, emotion, and pacing",
      "items": {
        "type": "object",
        "properties": {
          "speaker_id": {
            "type": "string",
            "format": "uuid",
            "description": "Character delivering this line"
          },
          "line_text": {
            "type": "string",
            "maxLength": 2000,
            "description": "The dialogue text spoken by the character"
          },
          "emotion": {
            "type": "string",
            "enum": ["neutral", "angry", "sad", "joyful", "scared", "sarcastic", "surprised", "thoughtful", "tense", "playful", "serious", "amused", "confused", "dismissive", "pleading"],
            "default": "neutral",
            "description": "Emotional delivery annotation"
          },
          "pause_before_ms": {
            "type": "integer",
            "minimum": 0,
            "default": 0,
            "description": "Pause duration before this line in milliseconds"
          },
          "pause_after_ms": {
            "type": "integer",
            "minimum": 0,
            "default": 0,
            "description": "Pause duration after this line in milliseconds"
          },
          "intensity": {
            "type": "string",
            "enum": ["low", "medium", "high"],
            "default": "medium",
            "description": "Delivery intensity"
          }
        },
        "required": ["speaker_id", "line_text"]
      }
    },
    "transition_in": {
      "type": "string",
      "enum": ["cut", "fade_in", "dissolve", "wipe", "zoom_in", "iris_in", "none"],
      "default": "cut",
      "description": "How this scene begins"
    },
    "transition_out": {
      "type": "string",
      "enum": ["cut", "fade_out", "dissolve", "wipe", "zoom_out", "iris_out", "none"],
      "default": "cut",
      "description": "How this scene ends"
    },
    "estimated_duration_sec": {
      "type": "integer",
      "minimum": 1,
      "description": "Estimated scene duration based on dialogue and pacing"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Scene creation timestamp (UTC)"
    },
    "updated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last modification timestamp (UTC)"
    }
  },
  "required": ["scene_id", "story_id", "index", "characters_present", "dialogue_script", "created_at"]
}
```

### Segment

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/segment.schema.json",
  "title": "Segment",
  "description": "A generation unit — one Scene processed through the two-stage pipeline. Tracks prompts, retries, and status. One segment per scene.",
  "type": "object",
  "properties": {
    "segment_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique segment identifier"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Parent story",
      "$ref": "story.schema.json"
    },
    "scene_id": {
      "type": "string",
      "format": "uuid",
      "description": "Scene this segment represents",
      "$ref": "scene.schema.json"
    },
    "index": {
      "type": "integer",
      "minimum": 0,
      "description": "Segment order within the story (unique per story)"
    },
    "stage1_prompt": {
      "type": ["string", "null"],
      "maxLength": 10000,
      "description": "Full prompt text sent to the image model for scene generation (null until generation runs)"
    },
    "stage2_prompt": {
      "type": ["string", "null"],
      "maxLength": 10000,
      "description": "Full prompt text sent to the video model (null until Stage 1 completes)"
    },
    "status": {
      "type": "string",
      "enum": ["pending", "stage1_running", "stage1_completed", "stage2_running", "completed", "failed", "user_review"],
      "description": "Current stage in the two-stage pipeline"
    },
    "stage1_retry_count": {
      "type": "integer",
      "minimum": 0,
      "maximum": 3,
      "default": 0,
      "description": "Number of Stage 1 regeneration attempts"
    },
    "stage2_retry_count": {
      "type": "integer",
      "minimum": 0,
      "maximum": 3,
      "default": 0,
      "description": "Number of Stage 2 regeneration attempts"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Segment creation timestamp (UTC)"
    },
    "updated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last status change timestamp (UTC)"
    }
  },
  "required": ["segment_id", "story_id", "scene_id", "index", "status", "created_at"]
}
```

### SceneImage

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/scene-image.schema.json",
  "title": "SceneImage",
  "description": "Stage 1 output — a generated image that captures all characters, setting, and spatial layout for a scene. Serves as the primary visual anchor for Stage 2 video generation.",
  "type": "object",
  "properties": {
    "image_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique image identifier"
    },
    "segment_id": {
      "type": "string",
      "format": "uuid",
      "description": "Segment that produced this image",
      "$ref": "segment.schema.json"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Parent story (denormalized for query performance)",
      "$ref": "story.schema.json"
    },
    "image_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "URL to the full-resolution scene image"
    },
    "thumbnail_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "URL to a thumbnail version for previews"
    },
    "width": {
      "type": "integer",
      "minimum": 1,
      "description": "Image width in pixels"
    },
    "height": {
      "type": "integer",
      "minimum": 1,
      "description": "Image height in pixels"
    },
    "model_used": {
      "type": "string",
      "enum": ["spotlight", "limelight", "premiere"],
      "description": "AI model tier that generated this image"
    },
    "provider_used": {
      "type": "string",
      "description": "AI provider that generated the image"
    },
    "prompt_used": {
      "type": "string",
      "description": "The Stage 1 prompt that produced this image"
    },
    "generation_time_ms": {
      "type": "integer",
      "minimum": 0,
      "description": "Time taken to generate this image in milliseconds"
    },
    "generated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Generation timestamp (UTC)"
    }
  },
  "required": ["image_id", "segment_id", "story_id", "image_url", "model_used", "generated_at"]
}
```

### SegmentVideo

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/segment-video.schema.json",
  "title": "SegmentVideo",
  "description": "Stage 2 output — the final animated video segment with synchronized dialogue, lip-sync, and character performance.",
  "type": "object",
  "properties": {
    "video_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique video identifier"
    },
    "segment_id": {
      "type": "string",
      "format": "uuid",
      "description": "Segment that produced this video",
      "$ref": "segment.schema.json"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Parent story (denormalized for query performance)",
      "$ref": "story.schema.json"
    },
    "video_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "URL to the video file in object storage / CDN"
    },
    "thumbnail_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "Video thumbnail URL"
    },
    "duration_ms": {
      "type": "integer",
      "minimum": 1,
      "description": "Video duration in milliseconds"
    },
    "width": {
      "type": "integer",
      "description": "Video width in pixels"
    },
    "height": {
      "type": "integer",
      "description": "Video height in pixels"
    },
    "fps": {
      "type": "integer",
      "minimum": 1,
      "description": "Frames per second"
    },
    "file_size_bytes": {
      "type": "integer",
      "minimum": 0,
      "description": "Video file size in bytes"
    },
    "model_used": {
      "type": "string",
      "enum": ["spotlight", "limelight", "premiere"],
      "description": "AI model tier that generated this video"
    },
    "provider_used": {
      "type": "string",
      "description": "AI provider that generated the video"
    },
    "quality_score": {
      "type": "number",
      "minimum": 0,
      "maximum": 1,
      "description": "QualityValidator score (0.0 to 1.0)"
    },
    "generation_time_ms": {
      "type": "integer",
      "minimum": 0,
      "description": "Time taken to generate this video in milliseconds"
    },
    "generated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Generation timestamp (UTC)"
    }
  },
  "required": ["video_id", "segment_id", "story_id", "video_url", "duration_ms", "model_used", "generated_at"]
}
```

### Export

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/export.schema.json",
  "title": "Export",
  "description": "A video export job — delivery of the final merged video (or individual scenes / audio extract) to the user. Video assembly and subtitle burn-in are handled by Merge All prior to export.",
  "type": "object",
  "properties": {
    "export_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique export identifier"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Story being exported",
      "$ref": "story.schema.json"
    },
    "user_id": {
      "type": "string",
      "format": "uuid",
      "description": "User who initiated the export",
      "$ref": "user.schema.json"
    },
    "format": {
      "type": "string",
      "enum": ["full_story", "individual_scenes", "audio_only"],
      "description": "Export format type"
    },
    "aspect_ratio": {
      "type": "string",
      "enum": ["9:16", "16:9", "1:1"],
      "description": "Output aspect ratio (inherited from story setup — not configurable at export)"
    },
    "resolution": {
      "type": "string",
      "enum": ["720p", "1080p", "4K"],
      "description": "Output resolution (locked at generation time — not configurable at export)"
    },
    "subtitle_included": {
      "type": "boolean",
      "default": false,
      "description": "Whether subtitles are burned into the video"
    },
    "status": {
      "type": "string",
      "enum": ["queued", "processing", "completed", "failed"],
      "description": "Current export job status"
    },
    "output_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "URL to the exported file in object storage"
    },
    "file_size_bytes": {
      "type": "integer",
      "minimum": 0,
      "description": "Exported file size in bytes"
    },
    "credits_consumed": {
      "type": "number",
      "minimum": 0,
      "description": "Credits consumed by this export (platform publishing, if applicable)"
    },
    "error_message": {
      "type": "string",
      "description": "Error details if export failed"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Export request timestamp (UTC)"
    },
    "completed_at": {
      "type": "string",
      "format": "date-time",
      "description": "Export completion timestamp (UTC)"
    }
  },
  "required": ["export_id", "story_id", "user_id", "format", "aspect_ratio", "resolution", "status", "created_at"]
}
```

### GenerationJob

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/generation-job.schema.json",
  "title": "GenerationJob",
  "description": "Records each generation attempt — one job per stage per attempt. Tracks which model was used, parameters sent, and the result.",
  "type": "object",
  "properties": {
    "job_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique job identifier"
    },
    "segment_id": {
      "type": "string",
      "format": "uuid",
      "description": "Segment being generated",
      "$ref": "segment.schema.json"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Parent story",
      "$ref": "story.schema.json"
    },
    "stage": {
      "type": "string",
      "enum": ["stage1", "stage2"],
      "description": "Which pipeline stage this job represents"
    },
    "model_label": {
      "type": "string",
      "enum": ["spotlight", "limelight", "premiere"],
      "description": "User-facing model tier used for this generation"
    },
    "provider": {
      "type": "string",
      "description": "Actual AI provider used"
    },
    "provider_model_id": {
      "type": "string",
      "maxLength": 100,
      "description": "Provider-specific model identifier"
    },
    "status": {
      "type": "string",
      "enum": ["queued", "running", "completed", "failed", "cancelled"],
      "description": "Current job status"
    },
    "attempt": {
      "type": "integer",
      "minimum": 0,
      "description": "Attempt number (0 = first attempt)"
    },
    "parameters": {
      "type": "object",
      "description": "Generation parameters sent to the provider",
      "properties": {
        "prompt_text": {
          "type": "string",
          "description": "The full prompt text sent to the provider"
        },
        "negative_prompt": {
          "type": "string",
          "description": "Optional negative prompt text"
        },
        "width": {
          "type": "integer",
          "description": "Output width in pixels"
        },
        "height": {
          "type": "integer",
          "description": "Output height in pixels"
        },
        "num_steps": {
          "type": "integer",
          "description": "Number of inference steps"
        },
        "seed": {
          "type": "integer",
          "description": "Random seed for reproducibility (null for random)"
        },
        "cfg_scale": {
          "type": "number",
          "minimum": 1,
          "maximum": 30,
          "description": "Classifier-free guidance scale"
        }
      }
    },
    "result": {
      "type": "object",
      "description": "Normalized result from the provider",
      "properties": {
        "output_url": {
          "type": "string",
          "format": "uri",
          "maxLength": 500,
          "description": "URL to the generated output in object storage"
        },
        "provider_job_id": {
          "type": "string",
          "description": "Provider-side job identifier for traceability"
        },
        "duration_ms": {
          "type": "integer",
          "minimum": 0,
          "description": "Generation duration on provider side in milliseconds"
        },
        "provider_metadata": {
          "type": "object",
          "description": "Provider-specific raw response metadata"
        }
      }
    },
    "error": {
      "type": "string",
      "description": "Error message if the job failed"
    },
    "cost_estimate": {
      "type": "number",
      "minimum": 0,
      "description": "Estimated cost in credits for this generation attempt"
    },
    "requested_at": {
      "type": "string",
      "format": "date-time",
      "description": "When the job was enqueued (UTC)"
    },
    "started_at": {
      "type": "string",
      "format": "date-time",
      "description": "When processing began (UTC)"
    },
    "completed_at": {
      "type": "string",
      "format": "date-time",
      "description": "When the job finished (UTC)"
    }
  },
  "required": ["job_id", "segment_id", "story_id", "stage", "model_label", "status", "attempt", "requested_at"]
}
```

### ContinuityState

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/continuity-state.schema.json",
  "title": "ContinuityState",
  "description": "Maintains story continuity across segments — the bridge between scenes. One per story. Cached in Redis during generation; canonical copy in PostgreSQL.",
  "type": "object",
  "properties": {
    "state_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique state identifier"
    },
    "story_id": {
      "type": "string",
      "format": "uuid",
      "description": "Story this continuity state tracks (one-to-one)",
      "$ref": "story.schema.json"
    },
    "last_segment_index": {
      "type": "integer",
      "minimum": -1,
      "default": -1,
      "description": "Index of the last completed segment (-1 if none)"
    },
    "last_scene_image_url": {
      "type": "string",
      "format": "uri",
      "maxLength": 500,
      "description": "URL of the most recent scene image (visual anchor for next segment)"
    },
    "last_scene_image_id": {
      "type": "string",
      "format": "uuid",
      "description": "Reference to the most recent SceneImage",
      "$ref": "scene-image.schema.json"
    },
    "emotional_state": {
      "type": "string",
      "maxLength": 100,
      "description": "Current emotional tone (e.g., 'tense', 'joyful', 'melancholic')"
    },
    "last_speaker": {
      "type": "string",
      "maxLength": 100,
      "description": "Name of the character who spoke last"
    },
    "last_action": {
      "type": "string",
      "description": "Most recent significant action (e.g., 'Sarah exits left')"
    },
    "next_scene_hint": {
      "type": "string",
      "description": "Preview of what happens next (for context-aware generation)"
    },
    "character_states": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "character_id": {
            "type": "string",
            "format": "uuid",
            "description": "Character UUID"
          },
          "character_name": {
            "type": "string",
            "maxLength": 100,
            "description": "Character name (denormalized for quick reference)"
          },
          "emotional_state": {
            "type": "string",
            "maxLength": 100,
            "description": "Current emotional state of the character"
          },
          "position": {
            "type": "string",
            "maxLength": 200,
            "description": "Current position / setting context (e.g., 'stage left', 'seated')"
          },
          "last_line_spoken": {
            "type": "string",
            "maxLength": 2000,
            "description": "Most recent line spoken by this character"
          },
          "last_scene_index": {
            "type": "integer",
            "minimum": 0,
            "description": "Index of the last scene this character appeared in"
          }
        },
        "required": ["character_id", "character_name"]
      },
      "description": "Per-character state entries (emotional state, position, last line)"
    },
    "emotional_timeline": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "segment_index": {
            "type": "integer",
            "minimum": 0,
            "description": "Segment/scene index"
          },
          "emotional_tone": {
            "type": "string",
            "maxLength": 100,
            "description": "Emotional tone at this point in the story"
          },
          "intensity": {
            "type": "string",
            "enum": ["low", "medium", "high"],
            "default": "medium",
            "description": "Emotional intensity level"
          }
        },
        "required": ["segment_index", "emotional_tone"]
      },
      "description": "Emotional arc across all completed segments"
    },
    "plot_summary": {
      "type": "string",
      "description": "Rolling plot summary for long-story context compression"
    },
    "updated_at": {
      "type": "string",
      "format": "date-time",
      "description": "Last state update timestamp (UTC)"
    }
  },
  "required": ["state_id", "story_id", "last_segment_index", "updated_at"]
}
```

### ModelProvider

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/model-provider.schema.json",
  "title": "ModelProvider",
  "description": "Configuration entry mapping a user-facing model label (Spotlight, Limelight, Premiere) to an AI provider and its adapter settings. Each provider declares its capabilities — which generation stages it supports. Infrastructure config, not user-generated data.",
  "type": "object",
  "properties": {
    "provider_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique provider configuration identifier"
    },
    "model_label": {
      "type": "string",
      "maxLength": 50,
      "description": "User-facing model name (unique)"
    },
    "provider_name": {
      "type": "string",
      "maxLength": 50,
      "description": "AI provider name (Kling, Veo, Sora, Gemini, etc.)"
    },
    "provider_model_id": {
      "type": "string",
      "maxLength": 100,
      "description": "Provider-specific model identifier"
    },
    "capabilities": {
      "type": "array",
      "items": {
        "type": "string",
        "enum": ["image_generation", "video_generation", "text_generation"]
      },
      "minItems": 1,
      "uniqueItems": true,
      "description": "Which generation capabilities this model supports. image_generation = Stage 1 scene images. video_generation = Stage 2 animated video. text_generation = LLM-assisted scene auto-segmentation and character suggestions. A model can declare one or more."
    },
    "stage": {
      "type": "string",
      "enum": ["stage1", "stage2", "both"],
      "description": "DEPRECATED — use capabilities instead. Which pipeline stage(s) this provider handles."
    },
    "capability_descriptors": {
      "type": "array",
      "items": {
        "type": "string",
        "maxLength": 100
      },
      "description": "Human-readable capability tags (e.g., 'fast turnaround', 'expressive faces')"
    },
    "adapter_config": {
      "type": "object",
      "description": "Provider-specific adapter configuration",
      "properties": {
        "api_endpoint": {
          "type": "string",
          "format": "uri",
          "description": "Base API URL for this provider"
        },
        "api_version": {
          "type": "string",
          "maxLength": 50,
          "description": "API version string used in requests"
        },
        "max_retries": {
          "type": "integer",
          "minimum": 0,
          "default": 3,
          "description": "Maximum retry attempts for failed API calls"
        },
        "timeout_seconds": {
          "type": "integer",
          "minimum": 1,
          "default": 120,
          "description": "Request timeout in seconds"
        },
        "extra_params": {
          "type": "object",
          "description": "Provider-specific extra configuration parameters (free-form JSON)"
        }
      }
    },
    "fallback_provider_id": {
      "type": "string",
      "format": "uuid",
      "description": "Alternate provider to use if this one is unavailable",
      "$ref": "model-provider.schema.json"
    },
    "is_active": {
      "type": "boolean",
      "default": true,
      "description": "Whether this provider is currently enabled"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Configuration creation timestamp (UTC)"
    }
  },
  "required": ["provider_id", "model_label", "provider_name", "capabilities", "is_active", "created_at"]
}
```

### CreditTransaction

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://dramatix.com/schema/credit-transaction.schema.json",
  "title": "CreditTransaction",
  "description": "Records every credit balance change — additions (purchases, grants, referrals, subscription renewals) and deductions (generation, regeneration, exports). Provides a full audit trail for billing and support.",
  "type": "object",
  "properties": {
    "transaction_id": {
      "type": "string",
      "format": "uuid",
      "description": "Unique transaction identifier"
    },
    "user_id": {
      "type": "string",
      "format": "uuid",
      "description": "User whose balance changed",
      "$ref": "user.schema.json"
    },
    "type": {
      "type": "string",
      "enum": ["grant", "purchase", "subscription_renewal", "referral_bonus", "generation", "regeneration", "export", "refund", "expiry", "admin_adjustment"],
      "description": "Category of credit change"
    },
    "amount": {
      "type": "number",
      "description": "Number of credits added (positive) or consumed (negative). Supports fractional credits (e.g., 0.2, 0.5, 1.5)."
    },
    "description": {
      "type": "string",
      "maxLength": 255,
      "description": "Human-readable description (e.g., 'Segment generation: Story X, Scene 3')"
    },
    "balance_after": {
      "type": "number",
      "description": "User's total credit balance after this transaction"
    },
    "reference_id": {
      "type": "string",
      "format": "uuid",
      "description": "Optional reference to the related entity (story_id, segment_id, payment_intent_id)"
    },
    "reference_type": {
      "type": "string",
      "enum": ["story", "segment", "export", "payment", "referral", "subscription"],
      "description": "Type of entity referenced by reference_id"
    },
    "created_at": {
      "type": "string",
      "format": "date-time",
      "description": "Transaction timestamp (UTC)"
    }
  },
  "required": ["transaction_id", "user_id", "type", "amount", "balance_after", "created_at"]
}
```

---

## Relationships

| Relationship | From | To | Cardinality | Note |
|-------------|------|----|-------------|------|
| User owns Story | `stories.user_id` | `users.user_id` | 1 : N | Cascade delete |
| User owns Character | `characters.user_id` | `users.user_id` | 1 : N | Cast library + story characters |
| Story has Characters | `characters.story_id` | `stories.story_id` | 1 : N | Nullable for cast library entries |
| Story contains Scenes | `scenes.story_id` | `stories.story_id` | 1 : N | Cascade delete, ordered by index |
| Story tracks ContinuityState | `continuity_states.story_id` | `stories.story_id` | 1 : 1 | Unique constraint |
| Character has CharacterRefs | `character_refs.character_id` | `characters.character_id` | 1 : N | Max 3 per character |
| Scene produces Segment | `segments.scene_id` | `scenes.scene_id` | 1 : 1 | One segment per scene |
| Segment produces SceneImage | `scene_images.segment_id` | `segments.segment_id` | 1 : 0..1 | Stage 1 output |
| Segment produces SegmentVideo | `segment_videos.segment_id` | `segments.segment_id` | 1 : 0..1 | Stage 2 output |
| Segment tracked by GenerationJobs | `generation_jobs.segment_id` | `segments.segment_id` | 1 : N | One job per stage per attempt |
| GenerationJob uses ModelProvider | `generation_jobs.provider` | `model_providers.provider_name` | N : 1 | Logical reference |
| ModelProvider fallback | `model_providers.fallback_provider_id` | `model_providers.provider_id` | 0..1 : 1 | Self-referential |
| SceneImage anchors ContinuityState | `continuity_states.last_scene_image_id` | `scene_images.image_id` | 0..1 : 1 | SET NULL on delete |
| User has CreditTransactions | `credit_transactions.user_id` | `users.user_id` | 1 : N | Audit trail, never deleted |
| Segment consumes credits (CreditTransaction) | `credit_transactions.reference_id` | `segments.segment_id` | 0..1 : N | Optional reference when type=generation/regeneration |
| Story produces Exports | `exports.story_id` | `stories.story_id` | 1 : N | Cascade delete |
| User initiates Exports | `exports.user_id` | `users.user_id` | 1 : N | Export history per user |
| Story scopes CharacterRelationship | `character_relationships.story_id` | `stories.story_id` | 1 : N | Relationships are story-scoped |
| Character is subject (from) | `character_relationships.from_character_id` | `characters.character_id` | 1 : N | Subject character's perspective |
| Character is target (to) | `character_relationships.to_character_id` | `characters.character_id` | 1 : N | Target character in the relationship |
| Unique constraint | — | — | — | `UNIQUE(story_id, from_character_id, to_character_id)` |

---

## Implementation Notes

The JSON Schema definitions above are the canonical data model. In the running system, they are implemented as:

- **ORM**: SQLModel (SQLAlchemy + Pydantic unified) — a single Python class serves as the DB table, API validation schema, and OpenAPI contract.
- **Database**: PostgreSQL (RDS / Aurora Serverless v2) with Alembic migrations.
- **Key decisions**: UUID primary keys, JSONB for flexible attributes and array fields (`personality_traits`, `character_states`, `emotional_timeline`, `preferences`), TIMESTAMPTZ for all timestamps, proper foreign keys with CASCADE/SET NULL.
- **Hot-path caching**: `ContinuityState` is cached in Redis (ElastiCache) during generation; canonical copy in PostgreSQL.

For the full PostgreSQL DDL, index strategy, and migration workflow, see [Architecture](architecture.md#data-model).
