# Dramatix User Flow

## Overview
This document outlines the end-to-end user journey for creating a dialogue-driven video story with Dramatix. The flow is character-centric and scene-based — users define who is speaking, what they say, and how they perform, while Dramatix handles the two-stage generation (scene image → video), continuity, and model routing.

## Key User Steps

### 1. Onboarding & Discovery
- User signs up or logs in.
- Lands on the dashboard showing: recent stories, saved character casts, quick-start templates.
- Can browse a template gallery (e.g., "Two friends argue at a café," "Detective interrogates suspect," "Bedtime adventure with talking animals").
- First-time users see a guided wizard that walks through creating a simple 2-character, 1-scene story in under 2 minutes.

### 2. Story Setup
- User creates a new story: provides a title, premise, genre, audience, and dialogue style (casual banter, dramatic, comedic, etc.).
- Selects the target model (Spotlight, Limelight, etc.) and video aspect ratio (9:16, 16:9, 1:1).
- Chooses language for dialogue generation.
- Result: A story project shell is created, ready for character and scene definition.

### 3. Character Creation & Casting
- User creates characters one by one, or imports from their cast library.
- For each character, the user provides:
  - **Visual attributes**: Appearance description, style, body language.
  - **Voice attributes**: Tone, accent, pitch, pace, emotional range.
  - **Personality traits**: Key traits, speech patterns, catchphrases.
  - **Relationships**: How this character relates to others in the story.
  - **Reference images**: Upload 1-3 images, or let the system auto-generate reference images from the visual description.
- Characters can be saved to the cast library for reuse in future stories.
- Auto-casting option: the system suggests characters from the user's library based on the story premise.

### 4. Scene Definition
- User defines story scenes in sequence.
- For each scene, the user provides:
  - **Setting**: Location, time of day, lighting, atmosphere.
  - **Characters present**: Select from the story's character list.
  - **Dialogue script**: Enter lines with speaker assignment, emotional delivery, intensity, and optional pauses.
  - **Actions**: Non-dialogue events (character enters, slams door, etc.).
  - **Transition hints**: How the scene begins and ends.
- The system estimates scene duration based on dialogue length and pacing.
- Scenes can be reordered via drag-and-drop.

### 5. Generation Review & Launch
- User reviews the full scene plan: character list, scene count, estimated total duration, model selection, and estimated credit cost.
- A cost preview shows estimated credits needed based on scene count, model selection, and expected duration.
- User confirms and launches generation.

### 6. Segment Generation (Two-Stage)
Generation proceeds segment-by-segment through the pipeline:

```
Scene N → [Stage 1: Scene Image] → [Stage 2: Video] → Preview → Next Scene
              ↑                            ↑
        Continuity Context          Scene Image + Character Refs
        from previous segment
```

- **Stage 1 (Scene Image)**: The system generates a scene frame showing all characters in the setting. User sees a thumbnail when complete (~2-5 seconds).
- **Stage 2 (Video)**: The system generates the animated video segment with dialogue, lip-sync, and performance (~15-45 seconds). Progress is streamed via WebSocket.
- Generation status is shown per segment: pending → stage1_running → stage1_completed → stage2_running → completed.
- If generation fails, the system retries the failing stage only (up to 3 attempts). Failed segments are flagged for user review.

### 7. Preview, Review & Edit
- User watches completed segments in an inline video player with playback controls.
- For each segment, the user can:
  - **Approve**: Mark as done, proceed to next segment.
  - **Regenerate**: Re-run the segment (preserves scene image if Stage 1 was good; can regenerate from Stage 1 or Stage 2 only).
  - **Edit dialogue**: Modify lines, emotional delivery, or pauses — triggers regeneration of the affected segment only.
  - **Adjust characters**: Swap character references or modify attributes — downstream segments update continuity context.
  - **Reorder scenes**: Drag-and-drop reordering — continuity context auto-updates; optionally regenerates affected segments.
- Changes to an earlier segment propagate: downstream segments are flagged for regeneration with updated continuity context.

### 8. Final Assembly & Export
- Once all segments are approved, the system concatenates them into a single continuous video with optional transition effects.
- Export options:
  - **Aspect ratios**: 9:16 (TikTok/Reels), 16:9 (YouTube), 1:1 (Instagram feed).
  - **Subtitles**: Auto-generated from dialogue script — burn-in or SRT download. Editable before export.
  - **Audio-only extract**: MP3 download of the dialogue track.
  - **Segment downloads**: Individual scene videos.
- **Direct publishing**: One-click share to connected TikTok, Instagram, or YouTube accounts.
- Story is saved to the user's library for future editing, duplicating, or using as a template.

## Detailed Flow Diagrams

### End-to-End Story Creation
```mermaid
flowchart TD
    A["Start: New Story"] --> B["Setup: Premise, Genre,<br/>Style, Model, Aspect Ratio"]
    B --> C{"Use existing<br/>cast?"}
    C -->|Yes| D["Import characters<br/>from cast library"]
    C -->|No| E["Create characters:<br/>visual, voice, personality,<br/>reference images"]
    D --> F["Define scenes"]
    E --> F
    F --> G["Enter dialogue script<br/>per scene with emotional<br/>annotations and pacing"]
    G --> H["Review plan:<br/>scenes, characters,<br/>estimated cost"]
    H --> I{"Approve &<br/>generate?"}
    I -->|No| F
    I -->|Yes| J["Launch generation"]
    J --> K["Generate segments<br/>one by one<br/>(two-stage pipeline)"]
    K --> L["Preview segment"]
    L --> M{"Satisfied?"}
    M -->|No| N{"What to fix?"}
    N -->|"Dialogue"| O["Edit dialogue lines<br/>→ regen segment"]
    N -->|"Performance"| P["Adjust char attributes<br/>→ regen segment"]
    N -->|"Visuals"| Q["Regen scene image<br/>→ regen video"]
    O --> L
    P --> L
    Q --> L
    M -->|Yes| R{"More segments?"}
    R -->|Yes| K
    R -->|No| S["Assemble final video"]
    S --> T["Export & Share"]
```

### Scene Editing & Continuity Propagation
```mermaid
flowchart TD
    A["User edits Scene N<br/>(dialogue, characters, mood)"] --> B["Segment N flagged<br/>for regeneration"]
    B --> C["Continuity State updated:<br/>new last_scene_image,<br/>emotional_state, last_action"]
    C --> D{"Are there downstream<br/>scenes (N+1, N+2...)?"}
    D -->|No| E["Done — story ready"]
    D -->|Yes| F["Downstream scenes flagged<br/>with stale continuity context"]
    F --> G{"User wants to<br/>regenerate downstream?"}
    G -->|"Auto (recommended)"| H["Regenerate Scene N+1<br/>with new continuity context"]
    G -->|"Manual review"| I["User reviews each<br/>downstream scene"]
    H --> J["Continuity State updated"]
    J --> K{"More downstream?"}
    K -->|Yes| H
    K -->|No| E
    I --> L{"Approved as-is?"}
    L -->|Yes| E
    L -->|No| H
```

### Two-Stage Generation Per Segment
```mermaid
sequenceDiagram
    participant User
    participant UI as Dramatix UI
    participant API as API / Orchestrator
    participant Router as Model Router

    UI->>API: Start generation for Segment N
    API->>API: Fetch continuity context
    API->>API: Select reference images
    API->>API: Build Stage 1 prompt

    API->>Router: Stage 1: Generate scene image
    Router-->>API: Scene image URL
    API-->>UI: Stage 1 complete (thumbnail)

    API->>API: Build Stage 2 prompt
    Note over API: Includes scene image +<br/>char refs + dialogue + context

    API->>Router: Stage 2: Generate video
    Router-->>API: Video URL
    API->>API: Validate quality

    alt Quality pass
        API->>API: Save assets + update continuity
        API-->>UI: Segment ready for preview
        UI-->>User: Play video segment
    else Quality fail
        API->>API: Refine prompt (retry stage 2)
        Note over API: Max 3 retries per stage
        API->>Router: Retry Stage 2
        Router-->>API: Retry result
    end
```

## User Experience Highlights

| Principle | Implementation |
|-----------|---------------|
| **Character-First** | Define characters once, use across all scenes. Cast library enables reuse across stories. |
| **Dialogue-Centric Input** | Users write what characters say — the system handles how they look and sound saying it. |
| **Guided Complexity** | Prompt wizards and templates abstract the structured prompt system for non-technical users. |
| **Stage Visibility** | Users see generation progress per stage (scene image thumbnail → video), not a single spinner. |
| **Isolated Retries** | Fix only what's broken — dialogue edit regenerates only that segment; scene image regen skips Stage 2 rework. |
| **Cost Transparency** | Estimated credit cost shown before generation; per-segment cost tracked during production. |
| **Platform-Native Export** | One-click publish in the correct aspect ratio for TikTok, Reels, Shorts, or YouTube. |

## Edge Cases & Error Handling

| Scenario | User Experience |
|----------|----------------|
| **Generation fails (all retries exhausted)** | Segment shows "Needs review" state. User can edit prompt parameters or scene definition and retry. |
| **Character reference image missing** | System auto-generates a reference image from the visual description on first use. User can replace it. |
| **3+ character group scene** | System auto-selects primary speaker + primary listener as priority refs. Other characters appear in scene image. |
| **User reorders scenes mid-generation** | Current segment finishes. Reordered segments get updated continuity context. Pending segments regenerate. |
| **Credit balance runs out mid-story** | Generation pauses. User tops up credits and resumes from the last completed segment. |
| **Export fails** | Partial export available (segments up to the failure point). Retry with error details. |
| **Long story (20+ scenes)** | Continuity state summarized to prevent context bloat. User can review and adjust summaries. |

## Advanced Workflows

### Team Collaboration Flow

```mermaid
flowchart TD
    A["Story owner invites<br/>collaborators via email"] --> B["Collaborator accepts<br/>invite and joins workspace"]
    B --> C{"Role assigned?"}
    C -->|"Editor"| D["Can edit scenes, dialogue,<br/>characters, and launch generation"]
    C -->|"Viewer"| E["Can view scenes, preview<br/>videos, and leave comments"]
    C -->|"Owner"| F["Full control: edit, delete,<br/>manage roles, billing"]
    
    D --> G["Edit scene or dialogue"]
    E --> H["Leave timestamped comment<br/>on specific scene or line"]
    
    G --> I{"Changes affect<br/>downstream scenes?"}
    I -->|Yes| J["Downstream segments flagged<br/>for regeneration with updated context"]
    I -->|No| K["Changes saved; no regeneration needed"]
    
    H --> L["Owner/editor reviews<br/>comment and resolves"]
    J --> M["Owner or editor approves<br/>regeneration"]
```

### Multi-Language Dubbing Flow

```mermaid
flowchart TD
    A["Story complete in<br/>original language"] --> B["User opens Dubbing panel"]
    B --> C["Select target language(s)<br/>from 50+ supported"]
    C --> D["System generates alternate<br/>audio tracks + adapts lip-sync<br/>per language (preserves voice<br/>characteristics and visual sync)"]
    D --> E["Preview dubbed segment<br/>with translated subtitles"]
    E --> F{"Lip-sync quality<br/>acceptable?"}
    F -->|No| G["Regenerate specific<br/>language track"]
    G --> E
    F -->|Yes| H{"More languages?"}
    H -->|Yes| D
    H -->|No| I["Export multi-language<br/>video or individual tracks"]
```

### Branching Dialogue Flow

```mermaid
flowchart TD
    A["User creates dialogue<br/>with choice points"] --> B["Define choice point:<br/>'Character says X → Scene A<br/>Character says Y → Scene B'"]
    B --> C["System generates both<br/>branch scenes independently"]
    C --> D["Preview branch A"]
    C --> E["Preview branch B"]
    D --> F["Approve or regenerate"]
    E --> F
    F --> G{"Viewer-facing<br/>interactive mode?"}
    G -->|Yes| H["Export as interactive video<br/>with clickable choices"]
    G -->|No| I["Export branch as<br/>standalone video"]
```

### Direct Platform Publishing Flow

```mermaid
flowchart TD
    A["Story exported and ready"] --> B["User selects Publish"]
    B --> C{"Platform account<br/>connected?"}
    C -->|No| D["OAuth flow:<br/>TikTok / Instagram / YouTube"]
    D --> E["Grant publish permissions"]
    E --> C
    C -->|Yes| F["Select target platform(s)"]
    F -->     G["Transcode to platform-native<br/>aspect ratio (if different<br/>from story's output format)"]
    G --> H["Add caption, hashtags,<br/>schedule time (optional)"]
    H --> I["Publish now or schedule"]
    I --> J["Monitor publish status<br/>via notification"]
```
