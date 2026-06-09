# Dramatix User Flow

> For the product concept, see [README](README.md). For detailed screen designs, see [Screens](screens.md). Feature IDs (e.g., `[F-001]`) reference [Features](features.md).

## Feature-to-Flow Mapping

| Step | Feature IDs | Features Involved |
|------|-------------|-------------------|
| 1. Onboarding & Discovery | F-001, F-014 | Auth & User Profile, Onboarding & Templates |
| 2. Story Setup | F-002, F-017 | Story Project Management, Story Cover Image |
| 3. Character Creation & Casting | F-003, F-102 | Character Creator, Cast Library (Phase 2) |
| 4. Scene Outlining | F-004 | Scene Planner (outline only — settings, characters, transitions) |
| 5. Per-Scene Builder | F-005, F-006, F-007, F-008, F-009, F-010, F-011, F-012, F-015 | Scene Studio (single-scene canvas with swipe navigation, end drawer for scenes/characters/details, bottom modal for generation + export), Prompt Engine, Stage 1 & 2, Continuity, Orchestrator, Preview Player, Segment Editing, Credit System — all per scene |
| 6. Final Assembly & Export | F-013, F-106 | Story Export, Subtitles (Phase 2) |

---

## Key User Steps

### 1. Onboarding & Discovery `[F-001, F-014]`
- User signs up or logs in. Forgot Password flow handles email-based account recovery via Firebase.
- Lands on the dashboard showing: recent stories, saved character casts, quick-start templates.
- Can browse a template gallery (e.g., "Two friends argue at a café," "Detective interrogates suspect," "Bedtime adventure with talking animals").
- First-time users see a guided wizard that walks through creating a simple 2-character, 1-scene story in under 2 minutes.

### 2. Story Setup `[F-002, F-017]`
- User creates a new story: provides a title, premise, genre, audience, and dialogue style (casual banter, dramatic, comedic, etc.).
- **Cover image**: Optionally upload a cover image from the device gallery/camera, or tap "Generate Cover" to auto-create one from the story premise, genre, and character descriptions (0.5 credits). If no cover is set, the first generated scene image will serve as the cover once Scene 1 completes.
- Selects the target model (Spotlight, Limelight, etc.) and video aspect ratio (9:16, 16:9, 1:1). Free tier restricted to 9:16 only — other ratios show an upgrade prompt.
- Chooses language for dialogue generation.
- Result: A story project shell is created, ready for character and scene definition.

### 3. Character Creation & Casting `[F-003, F-102]`
- User creates characters manually or uses AI to auto-generate a cast from the story premise. The auto-generate option builds an LLM prompt from the story's premise and genre, requesting a JSON array of characters with names, roles, visual/voice attributes, personality traits, speech patterns, and relationships. Generated characters are created as Character rows in the database and can be edited afterward.
- User can also import characters from their cast library.
- For each character, the user provides:
  - **Visual attributes**: Appearance description, style, body language.
  - **Voice attributes**: Tone, accent, pitch, pace, emotional range.
  - **Personality traits**: Key traits, speech patterns, catchphrases.
  - **Relationships**: How this character relates to others in the story.
  - **Reference images**: Upload 1-3 images, or let the system auto-generate reference images from the visual description.
- Characters can be saved to the cast library for reuse in future stories.
- Auto-casting option: the system suggests characters from the user's library based on the story premise.

### 4. Scene Outlining `[F-004]`
- User outlines *all* story scenes in sequence — a quick, lightweight bird's-eye view of the full narrative arc. No dialogue is written at this stage.
- For each scene, the user provides:
  - **Setting**: Location, time of day, lighting, atmosphere.
  - **Characters present**: Select from the story's character list.
  - **Transition hints**: How the scene begins and ends (character enters, fade in, etc.).
  - **Actions**: Non-dialogue events (character enters, slams door, etc.).
- Scenes can be reordered via drag-and-drop at any time.
- **Why outline first?** The Scene Planner provides narrative coherence — users can see the full story arc before committing to generation costs. Scene insertion, deletion, and reordering are cheap when no assets have been generated yet.

### 5. Per-Scene Builder `[F-005, F-006, F-007, F-008, F-009, F-010, F-011, F-012, F-015]`
Each scene is built, generated, and reviewed one at a time within the **Scene Studio** — a consolidated workspace that combines dialogue editing, generation, preview, and approval. The main canvas shows only the active scene's dialogue editor, with supporting tools in an end drawer and a bottom modal.

#### 5a. Write Dialogue
- **Main canvas**: Enter dialogue lines with speaker assignment, emotional annotations (angry, sad, joyful, sarcastic, etc.), pause controls, and line reordering via drag handles. This occupies the full remaining screen height.
- **Swipe navigation**: Swipe left/right on the dialogue area to navigate between scenes. AppBar shows "Scene 2 of 4". Scene indicator shows current scene title + setting with ← → chevrons.
- **End drawer**: Tap the info button (☰) in the AppBar to open an end drawer containing:
  - **Scene list**: Vertical tappable rows for each scene. Active scene highlighted with checkmark. Tap to switch. "Edit Outline" button links to Scene Planner.
  - **Characters**: Cast members for the current scene. Tap a character to quick-switch them as the speaker.
  - **Scene details**: Setting, mood, transitions, estimated duration, line count.
- **Live duration estimate**: Shown in the bottom bar, updated as lines are added/edited.
- **Save**: Bottom bar save button persists dialogue to the backend. Unsaved changes trigger a confirmation dialog on scene switch or back navigation.
- **Voice preview**: TTS playback of individual lines (future Slice 1.7).

#### 5b. Generate Scene
- User taps the **"Generate Scene"** button in the bottom bar.
- A **bottom modal sheet** slides up showing:
  - Scene info (number, title, duration, line count)
  - **Cost breakdown**: Stage 1 image (0.2cr), Stage 2 video (0.5cr), continuity processing (0.3cr), total (1cr)
  - **"Start Generation"** button (placeholder for Slice 1.11)
  - **"Export Story"** button — moved here from the main canvas (future Slice 1.13)
  - Generation progress placeholder area
- Modal is dismissible by swipe down.

#### 5c. Generation (Two-Stage)
Generation proceeds through the two-stage pipeline for the current scene:

```
Current Scene → [Stage 1: Scene Image] → [Stage 2: Video] → Preview
                     ↑                            ↑
               Continuity Context          Scene Image + Character Refs
               from previous scene
```

- **Stage 1 (Scene Image)**: The system generates a scene frame showing all characters in the setting. User sees a thumbnail when complete (~2-5 seconds).
- **Stage 2 (Video)**: The system generates the animated video segment with dialogue, lip-sync, and performance (~15-45 seconds). Progress is streamed via WebSocket.
- Generation status: pending → stage1_running → stage1_completed → stage2_running → completed.
- If generation fails, the system retries the failing stage only (up to 3 attempts).

#### 5d. Preview, Review & Edit
- User watches the completed scene in an inline video player with playback controls.
- For the scene, the user can:
  - **Approve**: Mark as done, move to the next scene.
  - **Regenerate**: Re-run the scene (preserves scene image if Stage 1 was good; can regenerate from Stage 1 or Stage 2 only).
  - **Edit dialogue**: Modify lines, emotional delivery, or pauses — triggers regeneration.
  - **Adjust characters**: Swap character references or modify attributes — downstream scenes update continuity context.

#### 5e. Add Next Scene or Insert
- **Add next scene**: Append a new scene after the last approved scene. Return to Step 5a.
- **Insert scene between existing scenes**: Insert a new scene at any position in the sequence. Downstream scenes (N+1, N+2, ...) are flagged with a **stale badge** — their continuity context may no longer be accurate. The user decides whether to regenerate downstream scenes or keep them as-is.
- All scenes can be generated independently and in any order — the system maintains continuity context per scene.

### 6. Final Assembly & Export `[F-013, F-106]`
- Once all segments are approved, the system concatenates them into a single continuous video with optional transition effects.
- Export options:
  - **Aspect ratios**: 9:16 (TikTok/Reels), 16:9 (YouTube), 1:1 (Instagram feed).
  - **Subtitles**: Auto-generated from dialogue script — burn-in or SRT download. Editable before export.
  - **Audio-only extract**: MP3 download of the dialogue track.
  - **Segment downloads**: Individual scene videos.
- **Direct publishing**: One-click share to connected TikTok, Instagram, or YouTube accounts.
- Story is saved to the user's library for future editing, duplicating, or using as a template.

## Detailed Flow Diagrams

### End-to-End Story Creation (Hybrid Flow)
```mermaid
flowchart TD
    A["Start: New Story"] --> B["Setup: Title, Premise,<br/>Cover Image, Genre,<br/>Model, Aspect Ratio"]
    B --> C{"Use existing<br/>cast?"}
    C -->|Yes| D["Import characters<br/>from cast library"]
    C -->|No| E["Create characters:<br/>visual, voice, personality,<br/>reference images"]
    D --> F["Scene Outlining:<br/>define all scenes' settings,<br/>characters present, transitions<br/>(no dialogue yet)"]
    E --> F
    F --> G["Select Scene N<br/>to build"]
    G --> H["Write dialogue for Scene N:<br/>lines, speaker, emotional<br/>annotations, pauses"]
    H --> I["Review scene plan +<br/>estimated credit cost"]
    I --> J{"Approve &<br/>generate?"}
    J -->|No| H
    J -->|Yes| K["Generate Scene N<br/>(two-stage pipeline)"]
    K --> L["Preview generated scene"]
    L --> M{"Satisfied?"}
    M -->|No| N{"What to fix?"}
    N -->|"Dialogue"| O["Edit dialogue lines<br/>→ regen scene"]
    N -->|"Performance"| P["Adjust char attributes<br/>→ regen scene"]
    N -->|"Visuals"| Q["Regen scene image<br/>→ regen video"]
    O --> L
    P --> L
    Q --> L
    M -->|Yes| R{"More scenes<br/>to build?"}
    R -->|"Next scene"| G
    R -->|"Insert scene"| S["Insert new scene<br/>→ downstream flagged stale"]
    S --> H
    R -->|No| T["Assemble final video"]
    T --> U["Export & Share"]
```

### Scene Editing & Continuity Propagation (Hybrid Flow)
```mermaid
flowchart TD
    A["User edits Scene N<br/>(dialogue, characters, mood)"] --> B["Scene N flagged<br/>for regeneration"]
    A --> C{"Is Scene N<br/>already generated?"}
    C -->|Yes| D["Regenerate Scene N<br/>with edited inputs"]
    C -->|No| E["Update scene definition<br/>(no cost yet)"]
    B --> F["Continuity State updated:<br/>new last_scene_image,<br/>emotional_state, last_action"]
    D --> F
    F --> G{"Are there downstream<br/>scenes (N+1, N+2...)?"}
    G -->|No| H["Done — scene ready"]
    G -->|Yes| I["Downstream scenes flagged<br/>with stale continuity badge"]
    I --> J{"User wants to<br/>regenerate downstream?"}
    J -->|"Auto (recommended)"| K["Regenerate Scene N+1<br/>with new continuity context"]
    J -->|"Keep as-is"| H
    K --> L["Continuity State updated"]
    L --> M{"More downstream?"}
    M -->|Yes| K
    M -->|No| H

    N["User inserts new scene<br/>between Scenes 2 and 3"] --> O["New scene becomes Scene 3;<br/>former Scene 3 → Scene 4, etc."]
    O --> I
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

| Principle | Implementation | Feature IDs |
|-----------|---------------|-------------|
| **Character-First** | Define characters once, use across all scenes. Cast library enables reuse across stories. | F-003, F-102 |
| **Outline Then Build** | Scene Planner provides bird's-eye narrative arc (fast, no cost). Each scene is then built, generated, and reviewed individually. | F-004, F-005 |
| **Dialogue-Centric Input** | Users write what characters say — the system handles how they look and sound saying it. | F-005, F-006 |
| **Immediate Feedback Loop** | Users see Scene 1's generated result before writing Scene 2's dialogue — enabling iterative learning and prompt refinement. | F-005, F-010, F-011 |
| **Guided Complexity** | Prompt wizards and templates abstract the structured prompt system for non-technical users. | F-006, F-014 |
| **Stage Visibility** | Users see generation progress per stage (scene image thumbnail → video), not a single spinner. | F-010 |
| **Isolated Retries** | Fix only what's broken — per-scene edits regenerate only that scene; downstream scenes flagged stale, not auto-destroyed. | F-012 |
| **Cost Transparency** | Per-scene credit cost shown before generation; per-scene cost tracked during production. Pay as you build. | F-015 |
| **Platform-Native Export** | One-click publish in the correct aspect ratio for TikTok, Reels, Shorts, or YouTube. | F-013 |

## Edge Cases & Error Handling

| Scenario | User Experience | Feature IDs |
|----------|----------------|-------------|
| **Generation fails (all retries exhausted)** | Scene shows "Needs review" state. User can edit prompt parameters or scene definition and retry. | F-007, F-008, F-012 |
| **Character reference image missing** | System auto-generates a reference image from the visual description on first use. User can replace it. | F-003 |
| **3+ character group scene** | System auto-selects primary speaker + primary listener as priority refs. Other characters appear in scene image. | F-006 |
| **User inserts new scene between generated scenes** | Existing scenes re-index. Downstream scenes flagged with stale badge. User decides whether to regenerate downstream. | F-004, F-009, F-012 |
| **User reorders scenes after some are generated** | Reordered scenes get updated continuity context. Scenes with stale context flagged; user chooses to regenerate or keep. | F-009, F-012 |
| **Credit balance runs out mid-scene** | Generation pauses. User tops up credits and resumes from the last completed stage. | F-015 |
| **Export fails** | Partial export available (scenes up to the failure point). Retry with error details. | F-013 |
| **Long story (20+ scenes)** | Continuity state summarized to prevent context bloat. User can review and adjust summaries. | F-009 |
