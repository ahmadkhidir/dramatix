# Dramatix User Flow

> For the product concept, see [README](README.md). For detailed screen designs, see [Screens](screens.md). Feature IDs (e.g., `[F-001]`) reference [Features](features.md).

## Feature-to-Flow Mapping

| Step | Feature IDs | Features Involved |
|------|-------------|-------------------|
| 1. Onboarding & Discovery | F-001, F-014 | Auth & User Profile, Onboarding & Templates |
| 2. Story Setup | F-002, F-017 | Story Project Management, Story Cover Image |
| 3. Story Detail (Hub) | F-002 | Story Detail — central hub for characters, scenes, and generation |
| 4. Character Creation & Casting | F-003, F-102 | Character Creator — accessed from Story Detail or Scene Studio end drawer |
| 5. Scene Studio (Builder + Management) | F-004, F-005, F-006, F-007, F-008, F-009, F-010, F-011, F-012, F-015 | Scene Studio — accessed from Story Detail. End drawer for scene management, generation modal for Merge All / Watch Full / Export. Character tap in end drawer → Character Creator. |
| 6. Export & Share | F-013, F-106 | Story Export, Subtitles (Phase 2) |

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
- Taps **Create Story** → navigates to **Story Detail** — the central hub for characters, scenes, and generation.

### 3. Story Detail (Hub) `[F-002]`
Story Detail is the central hub screen for each story. From here, the user accesses everything:
- **Cast section**: Shows all characters in the story. Tap a character → Character Detail. "Cast Characters" action chip → Character Creator. "Generate Cast" action chip → auto-generates cast via API.
- **Scenes section**: Lists all scenes with status badges. "Studio" header action → Scene Studio. Tap a scene card → Scene Studio with that scene selected (`?sceneId=`). **Disabled if story has 0 characters** — banner: "Cast at least one character before writing scenes."
- **Story info**: Title, status badge, credit cost, last-modified date.
- **Action bar**: Edit Story (reopens setup), Duplicate, Delete, Play Full Story, Export (for completed stories).

### 4. Character Creation & Casting `[F-003, F-102]`
- Accessed from **Story Detail** (Cast section action chips) or **Scene Studio** (tapping a character in the end drawer).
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
- Navigate back to Story Detail or forward to Scene Studio.

### 5. Scene Studio (Builder + Scene Management) `[F-004, F-005, F-006, F-007, F-008, F-009, F-010, F-011, F-012, F-015]`
The **Scene Studio** is the consolidated workspace — accessed from Story Detail. It combines dialogue writing, scene management, generation, preview, and export in one view. Characters can be accessed by tapping a character in the end drawer, which opens the Character Creator. **Cannot be accessed if the story has 0 characters.**

#### 5a. Scene Management (End Drawer)
Scene creation and management happens in the **end drawer** (info button in AppBar):
- **Add Scene**: Opens bottom modal form (title, location, time, mood, characters as FilterChips, transitions, direction notes).
- **Edit Scene**: ✏️ button on each scene row → same modal pre-filled.
- **Auto-Plan**: Generates scenes from story premise via LLM.
- **Reorder**: ≡ drag handles in ReorderableListView.
- **Split / Merge / Delete**: ⋮ popup menu on each scene row.
- **Tap to switch**: Tap a scene row to make it active.

#### 5b. Write Dialogue
- **Main canvas**: Enter dialogue lines with speaker assignment, emotional annotations, pause controls, and line reordering via drag handles. Occupies the full remaining screen height.
- **Swipe navigation**: Swipe left/right to navigate between scenes. AppBar shows "Scene 2 of 4".
- **Live duration estimate**: Shown in the bottom bar, updated as lines are added/edited.
- **Save**: Bottom bar save button persists dialogue to the backend. Unsaved changes trigger a confirmation dialog on scene switch or back navigation.
- **Voice preview**: TTS playback of individual lines (future Slice 1.7).

#### 5c. Generate Scene
- User taps the **"Generate Scene"** button in the bottom bar.
- A **bottom modal sheet** slides up showing:
  - Scene info (number, title, duration, line count)
  - **Cost breakdown**: Stage 1 image (0.2cr), Stage 2 video (0.5cr), continuity processing (0.3cr), total (1cr)
  - **"Start Generation"** button (placeholder for Slice 1.11)
  - Generation progress placeholder area
  - After generation completes: **three action buttons** in fixed header — **Merge All** (concatenates all scenes and bakes in subtitles), **Watch Full** (opens video player for preview), **Export** (downloads or shares the finished video)
- Modal is dismissible by swipe down.

#### 5d. Generation (Two-Stage)
Generation proceeds through the two-stage pipeline for the current scene:

```
Current Scene → [Stage 1: Scene Image] → [Stage 2: Video] → Preview
                     ↑                            ↑
               Continuity Context          Scene Image + Character Refs
               from previous scene
```

- **Stage 1 (Scene Image)**: The system generates a scene frame showing all characters in the setting. User sees a thumbnail when complete (~2-5 seconds).
- **Stage 2 (Video)**: The system generates the animated video scene with dialogue, lip-sync, and performance (~15-45 seconds). Progress is streamed via WebSocket.
- Generation status: pending → stage1_running → stage1_completed → stage2_running → completed.
- If generation fails, the system retries the failing stage only (up to 3 attempts).

#### 5e. Preview & Export
- After scenes are generated, user taps **Merge All** in the generate modal to concatenate all scenes into the full story video and bake in subtitles.
- User taps **Watch Full** → a full-screen video player overlay opens with playback controls (play/pause, scrub bar, 10s skip, full-screen). User watches the merged video to assess the result.
- User taps **Export** → opens the Export & Share screen: download the finished video to device, share via native share sheet, or publish directly to social platforms. No configuration — the video is already rendered at the story's aspect ratio and resolution.
- **No approval step** — the user decides when the result is solid and ready to export.
- If changes are needed: user closes the video player, returns to the main canvas, edits dialogue/characters/settings directly, regenerates the affected scene, taps Merge All again, previews, and exports. No extra modes, sheets, or steps.

#### 5f. Add Next Scene or Insert
- **Add next scene**: Append a new scene after the last scene. Return to Step 5b (Write Dialogue).
- **Insert scene between existing scenes**: Insert a new scene at any position in the sequence. Downstream scenes (N+1, N+2, ...) are flagged with a **stale badge** in the end drawer — their continuity context may no longer be accurate. The user decides whether to regenerate downstream scenes or keep them as-is.
- All scenes can be generated independently and in any order — the system maintains continuity context per scene.

### 6. Export & Share `[F-013]`
- After previewing via Watch Full and confirming satisfaction, user taps **Export** in the generate modal.
- The video is already rendered at the story's chosen aspect ratio and resolution — no configuration needed.
- Export actions:
  - **Download**: Save the finished video to device storage.
  - **Share**: Native OS share sheet (copy link, share to apps).
  - **Direct publishing**: One-click post to connected TikTok, Instagram, or YouTube accounts.
  - **Audio-only extract**: MP3 download of the dialogue track.
  - **Scene downloads**: Individual scene videos.
- If changes are needed after export, user can edit and regenerate freely, then re-merge and re-export — no limits.
- Story is saved to the user's library for future editing, duplicating, or using as a template.

## Detailed Flow Diagrams

### End-to-End Story Creation (Hybrid Flow)
```mermaid
flowchart TD
    A["Start: New Story"] --> B["Setup: Title, Premise,<br/>Cover Image, Genre,<br/>Model, Aspect Ratio"]
    B --> C{"Use existing<br/>cast?"}
    C -->|Yes| D["Import characters<br/>from cast library"]
    C -->|No| E["Create characters:<br/>visual, voice, personality,<br/>reference images"]
    D --> F["Scene Management<br/>(end drawer): define settings,<br/>characters present, transitions"]
    E --> F
    F --> G["Select Scene N<br/>to build"]
    G --> H["Write dialogue for Scene N:<br/>lines, speaker, emotional<br/>annotations, pauses"]
    H --> K["Generate Scene N<br/>(two-stage pipeline)"]
    K --> L["Preview via Watch Full<br/>in generate modal"]
    L --> M{"Satisfied?"}
    M -->|No| N["Edit dialogue, characters,<br/>or settings on main canvas<br/>→ regenerate scene"]
    N --> K
    M -->|Yes| R{"More scenes<br/>to build?"}
    R -->|"Next scene"| G
    R -->|"Insert scene"| S["Insert new scene<br/>→ downstream flagged stale"]
    S --> H
    R -->|No| T["Merge All → Watch Full<br/>→ Export & Share"]
```

### Scene Editing & Continuity Propagation (Hybrid Flow)
```mermaid
flowchart TD
    A["User edits Scene N<br/>(dialogue, characters, mood)"] --> B["Scene N flagged<br/>for regeneration"]
    A --> C{"Is Scene N<br/>already generated?"}
    C -->|Yes| D["User taps Generate Scene<br/>→ full regeneration"]
    C -->|No| E["Update scene definition<br/>(no cost yet)"]
    B --> F["Continuity State updated:<br/>new last_scene_image,<br/>emotional_state, last_action"]
    D --> F
    F --> G{"Are there downstream<br/>scenes (N+1, N+2...)?"}
    G -->|No| H["Done — scene ready"]
    G -->|Yes| I["Downstream scenes flagged<br/>with stale continuity badge<br/>in end drawer"]
    I --> H

    J["User inserts new scene<br/>between Scenes 2 and 3"] --> K["New scene becomes Scene 3;<br/>former Scene 3 → Scene 4, etc."]
    K --> I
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
        UI-->>User: Play video scene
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
| **Outline Then Build** | Auto-Plan in end drawer provides narrative structure (fast, no cost). Each scene is then written, generated, and previewed individually. | F-004, F-005 |
| **Dialogue-Centric Input** | Users write what characters say — the system handles how they look and sound saying it. | F-005, F-006 |
| **Immediate Feedback Loop** | Users see Scene 1's generated result before writing Scene 2's dialogue — enabling iterative learning and scene refinement. | F-005, F-010, F-011 |
| **Stage Visibility** | Users see generation progress per stage (scene image thumbnail → video), not a single spinner. | F-010 |
| **Isolated Retries** | Fix only what's broken — per-scene edits regenerate only that scene; downstream scenes flagged stale, not auto-destroyed. | F-012 |
| **Cost Transparency** | Per-scene credit cost shown before generation; per-scene cost tracked during production. Pay as you build. | F-015 |
| **Platform-Native Export** | One-click publish in the correct aspect ratio for TikTok, Reels, Shorts, or YouTube. | F-013 |

## Edge Cases & Error Handling

| Scenario | User Experience | Feature IDs |
|----------|----------------|-------------|
| **Generation fails (all retries exhausted)** | Scene shows "Needs review" state. User can edit scene definition (dialogue, characters, setting) and retry. | F-007, F-008, F-012 |
| **Character reference image missing** | System auto-generates a reference image from the visual description on first use. User can replace it. | F-003 |
| **3+ character group scene** | System auto-selects primary speaker + primary listener as priority refs. Other characters appear in scene image. | F-006 |
| **User inserts new scene between generated scenes** | Existing scenes re-index. Downstream scenes flagged with stale badge. User decides whether to regenerate downstream. | F-004, F-009, F-012 |
| **User reorders scenes after some are generated** | Reordered scenes get updated continuity context. Scenes with stale context flagged; user chooses to regenerate or keep. | F-009, F-012 |
| **Credit balance runs out mid-scene** | Generation pauses. User tops up credits and resumes from the last completed stage. | F-015 |
| **Export fails** | Partial export available (scenes up to the failure point). Retry with error details. | F-013 |
| **Long story (20+ scenes)** | Continuity state summarized to prevent context bloat. User can review and adjust summaries. | F-009 |
