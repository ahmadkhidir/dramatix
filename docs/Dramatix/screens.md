# Dramatix Screens

## Purpose
This document defines every screen in the Dramatix Flutter mobile app — their purpose, key elements, user interactions, state variations, and navigation relationships. It serves as the single source of truth for UI design and implementation.

> **Design philosophy**: Dramatix is a director's toolkit. Screens use the brand metaphor — users *cast* characters, *write* scenes, and *direct* performances. See [Branding](branding.md) for voice, tone, and color palette.

---

## Screen Map

```mermaid
graph TD
    subgraph AuthLayer["Authentication Layer"]
        SPLASH["Splash"]
        AUTH["Sign In / Sign Up"]
        ONBOARD["Onboarding Wizard"]
    end

    subgraph AppShell["App Shell — Bottom Navigation"]
        DASH["Dashboard"]
        STORIES["My Stories"]
        CAST_LIB["Cast Library"]
        PROFILE["Profile"]
    end

    subgraph StoryCreation["Story Creation Wizard"]
        NEW_STORY["New Story Setup"]
        CHAR_CREATE["Character Creator"]
        SCENE_PLAN["Scene Planner (Outline)"]
    end

    subgraph SceneStudio["Scene Studio — Per-Scene Builder"]
        SCENE_STUDIO["Scene Studio<br/>(Dialogue + Generate + Preview)"]
    end

    subgraph ExportFlow["Export & Share"]
        EXPORT["Export & Share"]
        PLATFORM_PUB["Platform Publish"]
    end

    subgraph LibraryViews["Library Detail Views"]
        STORY_DETAIL["Story Detail"]
        CHAR_DETAIL["Character Detail"]
        TEMPLATES["Template Gallery"]
    end

    subgraph AccountMgmt["Account & Billing"]
        CREDITS["Credit Management"]
        SUBSCRIPTION["Subscription Management"]
        SETTINGS["Settings"]
    end

    subgraph Phase2Screens["Phase 2 — Growth"]
        TEAM_WS["Team Workspace"]
        COMMENTS["Comment & Review"]
        MODEL_SEL["Model Selector"]
    end

    subgraph Phase3Screens["Phase 3 — Advanced"]
        DUBBING["Multi-Language Dubbing"]
        BRANCH_EDITOR["Branching Dialogue Editor"]
        API_KEYS["API & Enterprise"]
    end

    SPLASH --> AUTH
    AUTH --> ONBOARD
    ONBOARD --> DASH
    AUTH --> DASH

    DASH --> NEW_STORY
    DASH --> STORY_DETAIL
    DASH --> TEMPLATES

    NEW_STORY --> CHAR_CREATE
    CHAR_CREATE --> CHAR_CREATE
    CHAR_CREATE --> SCENE_PLAN
    SCENE_PLAN --> SCENE_STUDIO
    SCENE_STUDIO --> SCENE_STUDIO
    SCENE_STUDIO --> EXPORT
    EXPORT --> PLATFORM_PUB

    STORIES --> STORY_DETAIL
    CAST_LIB --> CHAR_DETAIL
    CHAR_DETAIL --> NEW_STORY

    PROFILE --> CREDITS
    PROFILE --> SETTINGS
    CREDITS --> SUBSCRIPTION

    DASH -.-> TEAM_WS
    SCENE_STUDIO -.-> COMMENTS
    MODEL_SEL -.-> NEW_STORY
    EXPORT -.-> DUBBING
    SCENE_STUDIO -.-> BRANCH_EDITOR
    PROFILE -.-> API_KEYS
```

> **Key**: Solid lines = Phase 1 primary navigation. Dashed lines = Phase 2/3 additions. Self-loops = repeated steps (e.g., create multiple characters, write multiple scenes).

---

## Screen Inventory

| # | Screen | Phase | Priority | Primary Persona |
|---|--------|-------|----------|-----------------|
| 1 | Splash | 1 | P0 | All |
| 2 | Sign In / Sign Up | 1 | P0 | All |
| 3 | Onboarding Wizard | 1 | P1 | First-time users |
| 4 | Dashboard | 1 | P0 | All |
| 5 | Template Gallery | 1 | P1 | Creators, Parents |
| 6 | New Story Setup | 1 | P0 | All |
| 7 | Character Creator | 1 | P0 | All |
| 8 | Scene Planner (Outline) | 1 | P0 | All |
| 9 | Scene Studio | 1 | P0 | Storytellers, Writers |
| 10 | Export & Share | 1 | P1 | Creators, Marketers |
| 11 | My Stories | 1 | P0 | All |
| 12 | Story Detail | 1 | P1 | All |
| 13 | Cast Library | 1 | P0 | All |
| 14 | Character Detail | 1 | P1 | All |
| 15 | Profile | 1 | P1 | All |
| 16 | Credit Management | 1 | P0 | All (paid) |
| 17 | Subscription Management | 1 | P1 | Paid users |
| 18 | Settings | 1 | P1 | All |
| 19 | Platform Publish | 1 | P2 | Creators, Marketers |
| 20 | Model Selector | 2 | P0 | All |
| 21 | Team Workspace | 2 | P1 | Marketers, Indie Devs |
| 22 | Comment & Review | 2 | P2 | Collaborators |
| 23 | Multi-Language Dubbing | 3 | P1 | Educators, Indie Devs |
| 24 | Branching Dialogue Editor | 3 | P2 | Storytellers, Indie Devs |
| 25 | API & Enterprise | 3 | P2 | Enterprise, Indie Devs |

---

## Shared Components

These reusable widgets appear across multiple screens. They are described here once and referenced by name in screen entries.

| Component | Description | Used On |
|-----------|-------------|---------|
| **CreditBadge** | Small pill showing current credit balance. Tapping opens Credit Management. | Dashboard, Scene Studio, navbar |
| **CharacterCard** | Compact card with avatar thumbnail, name, and voice/role summary. Swipe to expand. | Cast Library, Scene Planner, Story Detail |
| **CharacterPicker** | Bottom sheet grid of available characters for a story. Multi-select with confirmation. | Scene Planner, Scene Studio |
| **SceneStatusBadge** | Colored indicator per scene: gray (pending), blue (running), green (complete), red (failed), amber (stale — needs regeneration). | Scene Studio, Story Detail, My Stories |
| **ModelChip** | Small label showing selected model name (Spotlight/Limelight/Premiere) with cost indicator. | New Story Setup, Scene Studio |
| **VideoPlayer** | Reusable inline player with play/pause, scrub bar, and time display. Accepts R2 URL or local cache path. | Scene Studio, Story Detail, Export |
| **DialogueLine** | A single line in the script editor — speaker label, text, emotional annotation tag, pause control. | Scene Studio |
| **SceneCard** | Collapsible card showing scene index, thumbnail, setting summary, character count, duration, and status badge. | Scene Planner, Story Detail, Scene Studio |
| **CostPreview** | Small breakdown showing estimated credits for an action, with model multiplier if applicable. | Scene Studio, Export, Dubbing |
| **EmptyState** | Illustration + headline + body text + CTA. Used for empty lists throughout. | My Stories, Cast Library, Template Gallery |
| **WizardProgress** | Horizontal step indicator showing current position in the story creation flow (now 4 steps). | All wizard screens (6-8) |

---

## Phase 1 — MVP Screens

### 1. Splash

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Branded loading screen while the app initializes Firebase Auth, checks session, and loads user state. |
| **Persona** | All |
| **Key Elements** | Dramatix logo mark, animated stage-lighting effect, subtle loading indicator. |
| **Interactions** | None — auto-transitions. |
| **States** | |
| | *Loading* — Logo + animated lighting, no interaction. |
| | *Session found* — Transition to Dashboard. |
| | *No session* — Transition to Sign In. |
| | *Update required* — "A new version of Dramatix is available" with Update button. |
| **Navigation** | → Sign In / Sign Up (no session) or Dashboard (valid session). |
| **Branding** | Dramatic. Stage-spotlight animation evokes the theater metaphor. Use Backstage Black (`#1A1A2E`) background, Dramatic Crimson (`#D4343E`) accent. |

---

### 2. Sign In / Sign Up

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Authenticate users via Firebase Auth. First screen for unauthenticated users. |
| **Persona** | All |
| **Key Elements** | Dramatix logo + tagline ("Your characters are waiting."). Three auth buttons: *Continue with Apple*, *Continue with Google*, *Continue with Email*. Email option expands inline form (email + password for sign-in, adds name + confirm password for sign-up). Toggle link between "Sign In" / "Create Account" modes. **Forgot Password?** link on sign-in form triggers Firebase password reset email flow. |
| **Interactions** | Tap provider button → Firebase OAuth flow. Toggle mode link. Email form validation on submit. |
| **States** | |
| | *Default* — Three provider buttons + toggle. |
| | *Email expanded* — Inline form visible. |
| | *Submitting* — Button shows spinner. |
| | *Error* — Inline error message (invalid credentials, network error, account exists). |
| | *New user* — After first sign-in, route to Onboarding Wizard instead of Dashboard. |
| **Edge Cases** | Account exists with different provider — guide to link accounts. Network timeout — retry CTA. |
| **Navigation** | ← Splash. → Onboarding Wizard (first time) or Dashboard (returning). |

---

### 3. Onboarding Wizard

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Guide first-time users through creating a simple 2-character, 1-scene story in under 2 minutes. Teaches the core workflow while producing a real output. |
| **Persona** | First-time users (all personas). |
| **Key Elements** | **Step 1 — Welcome**: "Ready to direct your first scene?" with value prop bullets (character-driven, fully voiced, one-tap video). **Step 2 — Choose Template**: Grid of 3-4 simple starter templates ("Two friends at a café," "Detective interrogates suspect," "Bedtime adventure"). **Step 3 — Cast Characters**: Simplified character creator — name, basic appearance, voice tone. Pre-filled defaults from template. **Step 4 — Write One Line Each**: Two dialogue input fields, one per character. Pre-filled sample lines. **Step 5 — Generate**: "Your cast is ready. Let's see them perform." Launch button. Transitions to Scene Studio. |
| **Interactions** | Tap to advance steps. Back button to revisit previous steps. Skip wizard link ("I know what I'm doing — take me to the Dashboard"). |
| **States** | |
| | *Step indicator* — Horizontal dots showing progress (1/5 through 5/5). |
| | *Skip available* — Small text link at bottom of every screen. |
| | *Generating* — Transitions to Scene Studio for the onboarding story. |
| **Navigation** | ← Sign In. → Dashboard (on skip) or Scene Studio (on submit). |

---

### 4. Dashboard

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Home screen and launch point for all primary actions. Users see their recent work, access quick-start templates, and monitor their credit balance. |
| **Persona** | All |
| **Key Elements** | **Header**: "Welcome back, [Name]" + CreditBadge + notification bell. **Primary CTA**: Prominent "New Story" button (Dramatic Crimson, full-width near top). **Recent Stories**: Horizontal scrollable row of StoryCards (thumbnail, title, status badge, last-edited date). Empty state if no stories yet. **Quick Start**: Grid of 4-6 template cards below recent stories. **Cast Library shortcut**: "Your Cast" row showing up to 5 character avatars, with "View All" link. **Bottom Nav**: Home (active), My Stories, Cast Library, Profile. |
| **Interactions** | Tap New Story → New Story Setup. Tap story card → Story Detail. Tap template → New Story Setup (pre-filled). Tap character avatar → Character Detail. Tap CreditBadge → Credit Management. Pull-to-refresh updates story statuses. |
| **States** | |
| | *Populated* — Recent stories + templates + cast shown. |
| | *Empty (new user)* — Welcome illustration, "Cast your first characters" CTA. No recent stories. Templates and "New Story" still visible. |
| | *Loading* — Skeleton cards for recent stories. |
| | *Low credits* — CreditBadge turns amber (Stage Gold), tapping shows quick top-up sheet. |
| | *Zero credits* — CreditBadge shows "0" in red, inline banner: "Top up credits to generate more scenes." |
| **Edge Cases** | Story status updates push via WebSocket — cards update in real-time without refresh. Notification badge on bell if generation completes while user is elsewhere. |
| **Navigation** | → New Story Setup, Story Detail, Template Gallery, Character Detail, Credit Management. |

---

### 5. Template Gallery

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Browse and preview pre-built story templates organized by genre, cast size, and tone. One-tap start with pre-filled characters and scenes. |
| **Persona** | Creators, Parents (lower barrier to entry). |
| **Key Elements** | **Genre tabs**: Horizontal scrollable filter — Drama, Comedy, Adventure, Romance, Mystery, Educational, Kids. **Template grid**: 2-column grid of template cards. Each card: cover image (generated scene still), title, tagline, cast count, scene count, estimated credits. **Search bar**: Text search by title or keyword. **Template detail** (modal or push): Full description, full character list with avatars, scene summaries, "Start This Story" CTA. |
| **Interactions** | Tap genre tab → filter grid. Tap template card → detail view. Tap "Start This Story" → New Story Setup (pre-filled). |
| **States** | |
| | *Populated* — Templates for selected genre. |
| | *Empty genre* — "No templates in this genre yet. Try another, or start from scratch." |
| | *Loading* — Skeleton grid. |
| **Navigation** | ← Dashboard (back). → New Story Setup (pre-filled). |

---

### 6. New Story Setup (Wizard Step 1)

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Define the high-level parameters for a new story project before casting characters or writing scenes. |
| **Persona** | All |
| **Key Elements** | **WizardProgress** step indicator (Step 1 of 4). **Title field**: Text input for story title. **Premise field**: Multi-line text area for the story concept. **Cover image** (optional): Large tappable area with camera icon. Three states: empty placeholder ("Add a cover image"), uploaded photo from gallery/camera, or auto-generated image. **"Generate Cover" button**: Below the cover area — auto-creates a cinematic cover still from the story premise, genre, and character descriptions (0.5 credits). If no cover is set, the first generated scene image will automatically become the cover. **Genre selector**: Chip row — Drama, Comedy, Adventure, Romance, Mystery, Thriller, Sci-Fi, Fantasy, Historical, Custom. **Audience selector**: Chip row — General, Kids, Teens, Adults. **Dialogue style**: Chip row — Casual Banter, Dramatic, Comedic, Formal, Tense, Heartfelt, Educational. **ModelChip**: Shows Spotlight (Phase 1), with info tooltip explaining the option. **Aspect ratio**: Segmented control — 9:16 (vertical), 16:9 (horizontal), 1:1 (square). Free tier: 16:9 and 1:1 are locked with an upgrade prompt ("Unlock all aspect ratios with Creator"). **Language**: Dropdown for dialogue language (English default). **Next button**: "Cast Characters →" advances to Character Creator. |
| **Interactions** | All fields optional except title. ModelChip shows info sheet on tap. Next button validates title is non-empty. Back exits wizard (confirmation dialog if content entered). |
| **States** | |
| | *Default* — Empty fields with placeholder text. |
| | *Pre-filled (from template)* — Fields populated from template; user can edit any field. |
| | *Validation error* — Title field shows "Give your story a title" if left empty on Next tap. |
| **Navigation** | ← Dashboard or Template Gallery (back). → Character Creator. |

---

### 7. Character Creator (Wizard Step 2)

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Define each character's visual appearance, voice, personality, and relationships. Characters can be saved to the cast library for reuse. |
| **Persona** | All |
| **Key Elements** | **WizardProgress** (Step 2 of 4). **Generate Characters button** (wizard mode only): `OutlinedButton` with StageGold color and `auto_awesome` icon. Appears in the empty state ("No characters yet") and in the content area above the character form when below the 4-character limit. Tapping calls the auto-generate API (`POST /api/v1/characters/auto-generate`) which builds an LLM prompt from the story premise/genre and returns character profiles. **Character list**: Horizontal scrollable row of character avatars (add new card at the end). Tapping a character selects it for editing. **Character form** (for selected character): **Name** field. **Visual attributes**: Text description + "Generate Reference Image" button. Reference image grid (up to 3 slots — tap to upload from gallery/camera or auto-generate). **Voice attributes**: Tone selector (warm, sharp, soft, booming, raspy, etc.), accent dropdown, pitch slider, pace slider. **Personality traits**: Multi-select chip row (confident, anxious, sarcastic, nurturing, cold, etc.) + free-text field. **Relationship note**: Text field describing how this character relates to others in the story. **Delete character**: Remove from story (not from cast library). **Add Character**: "+" card at end of character row. MVP limit: 1-4. **Save to Cast Library** toggle. **Next button**: "Plan Scenes →". |
| **Interactions** | Tap character avatar → load form. Tap "+" → new blank character. Upload reference images from gallery/camera. Auto-generate reference image (consumes 0.2 credits). Swipe character card to delete. |
| **States** | |
| | *No characters yet* — "No characters yet. Every story needs a cast." with "Add First Character" CTA. In wizard mode, additionally shows "Generate Characters" button. |
| | *1-3 characters (wizard mode)* — Character row + form for selected character. "Generate Characters" button visible above the form (calls auto-generate API; enforces 4-char limit). |
| | *1-4 characters* — Character row + form for selected character. |
| | *MVP limit (4)* — "+" card disabled with tooltip: "Free tier supports up to 4 characters." "Generate Characters" button hidden. |
| | *Generating characters* — "Generate Characters" button shows spinner; character list shows skeleton cards. |
| | *Generation error* — Inline error message with retry option. |
| | *Reference image generating* — Slot shows skeleton with spinner. |
| | *Reference image ready* — Thumbnail with tap-to-view-full option. |
| **Edge Cases** | At least 1 character required to proceed. Auto-generated ref image fails → slot shows retry button. User navigates back → character data preserved in draft. |
| **Navigation** | ← New Story Setup. → Scene Planner. Also reachable from Scene Planner to add/edit characters. |

---

### 8. Scene Planner — Outline (Wizard Step 3)

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Define the full story scene sequence as a lightweight outline — settings, character presence, and transitions. **No dialogue is written here.** This step provides narrative coherence: users see the complete story arc before committing to per-scene generation costs in the Scene Studio. |
| **Persona** | All |
| **Key Elements** | **WizardProgress** (Step 3 of 4). **Auto-plan toggle**: "Let Dramatix plan your scenes" — generates scene outlines from premise + characters. When enabled, scenes appear in the list. **Scene list**: Vertical scrollable list of SceneCards. Each card shows: scene number, setting thumbnail (placeholder until generated), setting name, characters present (avatar row). Drag handle for reordering. **Add Scene button**: Opens an inline form to define a new scene. **Scene form** (inline or per card): **Setting** text field (location, time of day, mood). **Characters Present** — CharacterPicker (multi-select from story's cast). **Scene direction note**: Optional text field for actions, transitions, camera notes. Insert scene between existing scenes via long-press context menu. **Next button**: "Build Scenes →" advances to Scene Studio. |
| **Interactions** | Drag-and-drop to reorder scenes. Tap a SceneCard to edit inline. Tap "+" to add new scene. Insert scene via long-press → "Insert Scene Above/Below". Auto-plan generates outlines; user can edit, reorder, or delete. CharacterPicker opens as bottom sheet. |
| **States** | |
| | *No scenes* — "Your stage is set. Outline the first scene." with auto-plan suggestion and manual add button. |
| | *Auto-plan loading* — Skeleton cards appear. |
| | *Scenes outlined* — Scrollable list with reorder handles. |
| | *Character missing from story* — If user deletes a character, scenes using that character show a warning badge. |
| **Edge Cases** | At least 1 scene required to proceed. Free tier: max 5 scenes. Auto-plan may suggest more — user must trim. Scene with 0 characters = establishing shot (environmental only). Outlining is free — no credits consumed until generation in Scene Studio. |
| **Navigation** | ← Character Creator. → Scene Studio. Also reachable from Scene Studio to add/reorder/insert scenes. |

---

### 9. Scene Studio — Per-Scene Builder

| Attribute | Detail |
|-----------|--------|
| **Purpose** | The central creative workspace where each scene is built, generated, and reviewed — all in one view. Replaces the former separate Dialogue Editor, Story Review & Launch, Generation Progress, and Preview & Review screens. The main canvas shows only the active scene's dialogue editor. Scene list, character picker, and scene details live in an end drawer. Swipe left/right to navigate between scenes. |
| **Persona** | Storytellers, Writers (heaviest use). |
| **Key Elements** | **AppBar**: Back button (→ Scene Planner), scene counter ("Scene 2 of 4"), info button (opens end drawer). **WizardProgress**: "Step 4 of 4". **Scene indicator**: Current scene title + setting (with ← → chevrons when swipable). **Dialogue area** (full remaining height): Vertical scrollable list of DialogueLine components. Each line: **Speaker selector** (dropdown of characters in this scene), **Line text** (multi-line input, styled in script/monospace font), **Emotion annotation** (chip selector), **Pause control** (small slider). **Swipe navigation**: Swipe left/right on the dialogue area to navigate between scenes (velocity-based, ~300px/s threshold). **Bottom bar**: Live duration estimate, Add Line button, Save button (conditional), and **Generate Scene** button (primary CTA). **End drawer** (info button): Three sections — **(1) Scene list**: Vertical tappable rows for each scene, active scene highlighted with checkmark, "Edit Outline" button. **(2) Characters**: Character rows for the current scene's cast, tap to quick-switch speaker. **(3) Scene details**: Setting, mood, transitions, estimated duration, line count. **Generate bottom modal**: Shown when Generate Scene is tapped. Contains cost breakdown (Stage 1, Stage 2, continuity, total), Start Generation button (placeholder for S-1.11), generation progress placeholder, and **Export Story** button (future S-1.13). |
| **Interactions** | Write dialogue per scene. Swipe left/right to switch between scenes. Tap info button → end drawer for scene list, characters, details. Tap a scene in drawer → switch to that scene. Tap a character in drawer → quick-switch as speaker. Tap Generate Scene → bottom modal with cost preview + generation. Save dialogue via save button or auto-save before scene switch. |
| **States** | |
| | *Scene pending (no dialogue)* — "Write the first line. Who's speaking?" with Add First Line CTA. Empty scene shows chevrons in scene indicator. |
| | *Dialogue written, not generated* — Script visible, duration shown, Generate button active. |
| | *Generating (Stage 1)* — Placeholder in the bottom modal (TODO S-1.11). |
| | *Generating (Stage 2)* — Placeholder in the bottom modal (TODO S-1.11). |
| | *Generation complete* — Future: inline video player with approve/regenerate/edit actions. |
| | *Generation failed* — Future: error message with retry specific stage or edit dialogue options. |
| | *Scene approved* — Future: SceneStatusBadge green, advance to next scene. |
| | *Scene stale (downstream flagged)* — Future: SceneStatusBadge amber with tooltip. |
| | *Balance insufficient* — Generate button disabled, "Need X more credits" with quick top-up CTA. |
| | *Scene with 0 characters* — "This is an establishing shot. No dialogue needed." Skip dialogue, generate scene image only, no Stage 2. |
| | *End drawer closed* — Default. Dialogue area fills the screen. |
| | *End drawer open* — 78% screen width drawer shows scenes, characters, and scene details. |
| | *Generate modal open* — Bottom sheet with cost preview, generation button, export link. Dismissible by swipe down. |
| **Edge Cases** | Character removed from scene after dialogue written → speaker selector shows warning, lines remain but marked. Inserting scene between generated scenes → new scene starts pending, downstream scenes flagged stale. Reordering in Scene Planner → reflected immediately in drawer scene list. Swipe past first/last scene → no action (chevrons hidden). Unsaved changes on scene switch or back navigation → confirmation dialog (Save & Switch, Discard, Cancel). |
| **WebSocket Events** | `generation:status` updates scene status badge. `scene:preview` loads thumbnail. `scene:complete` triggers inline player. `generation:error` updates scene to failed state. `credit:update` refreshes credit counter. (All future — Slice 1.11). |
| **Navigation** | ← Scene Planner (back). End drawer (info button). Generate modal (bottom sheet, swipe dismiss). Scene switch (swipe left/right or drawer list tap). → Export & Share (future, via generate modal). Can jump to Scene Planner via "Edit Outline" in drawer. |

#### Why the Consolidation?

The previous wizard separated concerns across four screens:
1. **Dialogue Editor** — write dialogue for all scenes
2. **Story Review & Launch** — review full plan, launch all generation
3. **Generation Progress** — watch all scenes generate
4. **Preview & Review** — review each generated scene

The **Scene Studio** collapses these into one per-scene view:

| Benefit | Why It Matters |
|---------|---------------|
| **Immediate feedback loop** | Users see Scene 1's output before writing Scene 2 — enabling iterative learning and prompt refinement. |
| **Better cost control** | Generate and pay for one scene at a time. No all-or-nothing commitment. |
| **Reduced context switching** | Dialogue, scene info, characters, and export are all accessible without navigating between screens. |
| **Natural creative flow** | Storytellers develop scenes sequentially, letting each scene inform the next — the tool now matches the creative process. |
| **Pipeline unchanged** | The two-stage generation pipeline still processes scene-by-scene — only the UX wrapper changed. |
| **Swipe navigation** | Swipe left/right to move between scenes without leaving the writing surface. |
| **End drawer** | Scene list, character picker, and scene details are one tap away via the info button. |
| **Bottom modal** | Generate + export controls appear as a focused sheet without cluttering the writing canvas. |

---

### 10. Export & Share

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Configure export settings and produce the final video file(s). One-click share or download options. |
| **Persona** | Creators, Marketers |
| **Key Elements** | **Aspect ratio selector**: Segmented control — 9:16, 16:9, 1:1. Shows preview frame. **Resolution selector**: 720p (free), 1080p (paid), 4K (Studio — Phase 3). **Subtitle toggle**: On/off. When on: burn-in subtitles (auto-generated from dialogue script). "Edit Subtitles" link opens inline editor. **Export format**: Radio — Full Story (concatenated with transitions), Individual Scenes (ZIP), Audio Only (MP3). **Export progress**: Progress bar during transcoding + concatenation. **Download button**: Saves to device. **Share sheet**: Native OS share (copy link, share to apps). **Platform Publish button**: Opens Platform Publish screen (Phase 1 basic, Phase 3 advanced). **CostPreview**: Shows any additional credit costs (subtitle burn-in: 0.5 credits). |
| **Interactions** | Select aspect ratio, resolution, subtitle preferences. Edit subtitle text inline. Tap Download → device save dialog. Tap Share → native share sheet. Tap Platform Publish → push to Platform Publish screen. |
| **States** | |
| | *Configuring* — All options interactive. |
| | *Exporting* — Progress bar, options disabled. "Rendering your story..." |
| | *Ready* — Download + Share buttons active. |
| | *Export failed* — "Rendering failed. Try a lower resolution or contact support." |
| **Edge Cases** | 4K option disabled for non-Studio users with upgrade prompt. Subtitle editing available only for burn-in export. Large stories (20+ scenes) may take longer to concatenate — show estimated time. |
| **Navigation** | ← Scene Studio. → Platform Publish. Story saved to My Stories on completion. |

---

### 11. My Stories

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Browse, search, and manage all user-created stories. Grid or list view with status filters. |
| **Persona** | All |
| **Key Elements** | **View toggle**: Grid / List icons. **Filter chips**: All, Drafts, Generating, Ready, Failed. **Sort dropdown**: Newest, Oldest, Last Modified, Title A-Z. **Story grid/list**: Each story card shows: thumbnail (first scene image or placeholder), title, status badge (SceneStatusBadge style), last-edited date, scene count, credit cost. **Search bar**: Text search by title. **Empty state**: "No stories yet. Ready to direct your first scene?" with New Story CTA. |
| **Interactions** | Tap story card → Story Detail. Long-press → context menu (Duplicate, Delete, Share). Pull-to-refresh syncs status from server. |
| **States** | |
| | *Populated* — Stories shown per filter/sort. |
| | *Empty* — Illustration + CTA. |
| | *Loading* — Skeleton cards. |
| | *Filtered empty* — "No stories match this filter." |
| **Navigation** | ← Dashboard (bottom nav). → Story Detail. → New Story Setup (via empty state CTA). |

---

### 12. Story Detail

| Attribute | Detail |
|-----------|--------|
| **Purpose** | View and manage a single story — play the full video, inspect scenes, edit, or duplicate. |
| **Persona** | All |
| **Key Elements** | **Cover image**: Hero image at the top of the screen — either the user-set cover, the auto-generated cover, or the first scene image. Tapping opens options: "Change Cover" (upload new), "Generate Cover" (0.5 credits, if premise/genre available), or "Use Scene Image" (revert to first scene image). **Header**: Story title, status badge, credit cost, last-modified date. **Action bar** (draft state): Edit Story (reopens wizard), Duplicate, Delete (with confirmation), and two context-sensitive action chips — **"Cast Characters"** (navigates to Character Creator at `/story/:storyId/characters`) and **"Generate Cast"** (calls the auto-generate API; shows spinner during generation). Play Full Story available for ready stories. **Cast section**: Horizontal scrollable CharacterCards fetched via `CharacterRepository.listByStory()`. Each card shows name, role, voice summary, and avatar thumbnail. Tap a card → Character Detail. **Scene breakdown**: Vertical SceneCard list — tapping a scene opens it in Scene Studio. **Export button**: Opens Export & Share (if story is ready). **Credit breakdown**: Credits spent on this story (regenerations included). |
| **Interactions** | Play Full Story → inline VideoPlayer of concatenated video. Edit Story → enters wizard at the step where the story left off. "Cast Characters" action chip → navigate to Character Creator screen for this story. "Generate Cast" action chip → calls auto-generate API (`POST /api/v1/characters/auto-generate`) with loading state. Duplicate → creates copy with "(Copy)" suffix. Delete → confirmation dialog. Tap a CharacterCard → Character Detail. |
| **States** | |
| | *Draft* — Play disabled. Edit, Duplicate, Delete, "Cast Characters" and "Generate Cast" action chips available. Cast section shows real characters. |
| | *Cast loading* — Spinner in the Cast section. Error state includes retry button. |
| | *Cast empty (draft)* — "No characters cast yet. Every story needs a cast." with "Cast Characters" and "Generate Cast" CTA buttons. |
| | *Generating* — "Your cast is performing..." with link to Scene Studio. Cast section still visible. |
| | *Ready* — Play, Export, Duplicate, Delete available. |
| | *Failed* — Warning banner. "Some scenes need review." Link to Scene Studio. |
| | *Generating cast* — "Generate Cast" chip shows spinner; Cast section shows skeleton cards during API call. |
| **Navigation** | ← My Stories. → Scene Studio, Export & Share. |

---

### 13. Cast Library

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Browse, search, and manage saved character profiles. Import characters into new or existing stories. |
| **Persona** | All |
| **Key Elements** | **Search bar**: Search by character name or trait. **Sort/Filter**: Name, Recently Used, Voice Type, Genre tags. **Character grid**: 2-column grid of CharacterCards. Each card: avatar (reference image thumbnail), name, voice summary, story count ("Used in 3 stories"). **Import to Story button**: Selects a story (bottom sheet picker) and adds the character. **Create New Character**: Button at top, opens Character Creator standalone (not in wizard). **Empty state**: "No characters in your cast library yet. Save characters during story creation to reuse them." |
| **Interactions** | Tap card → Character Detail. Long-press → Delete, Duplicate, Import to Story. Pull-to-refresh. |
| **States** | |
| | *Populated* — Grid of saved characters. |
| | *Empty* — Illustration + CTA to create first character. |
| | *Free tier limit (5)* — "+" card disabled with upgrade prompt. |
| **Navigation** | ← Dashboard (bottom nav). → Character Detail, Character Creator (standalone). |

---

### 14. Character Detail

| Attribute | Detail |
|-----------|--------|
| **Purpose** | View full character profile — visual references, voice settings, personality, and usage across stories. |
| **Persona** | All |
| **Key Elements** | **Header**: Character name, avatar (full reference image), "Used in X stories" badge. **Reference Images**: Full-width gallery of 1-3 reference images. Tap to view full-screen. **Voice Profile**: Tone, accent, pitch, pace displayed as labeled values. "Preview Voice" button plays a sample line. **Personality**: Trait chips + free-text description. **Relationships**: List of related characters (if any). **Stories Used In**: Horizontal scrollable story cards where this character appears. **Actions**: Edit (opens Character Creator pre-filled), Duplicate, Delete, Import to Story. |
| **Interactions** | View reference images full-screen. Preview voice. Tap story card → Story Detail. Edit → Character Creator. |
| **States** | |
| | *Full profile* — All sections populated. |
| | *No reference images* — "Add reference images to help your character stay consistent across stories." |
| | *No stories used in* — "This character hasn't been cast in any stories yet." |
| **Navigation** | ← Cast Library. → Character Creator (edit mode). → Story Detail (via story cards). |

---

### 15. Profile

| Attribute | Detail |
|-----------|--------|
| **Purpose** | User account overview — display name, email, subscription tier, connected accounts. |
| **Persona** | All |
| **Key Elements** | **Avatar**: Profile photo (from auth provider or custom upload). **Display name**: Editable. **Email**: Read-only from auth provider. **Subscription badge**: Current tier (Free / Creator / Pro / Studio) with expiration or renewal date. **Credit balance**: CreditBadge, tappable → Credit Management. **Connected accounts**: List of linked social platforms (TikTok, Instagram, YouTube) with connection status. **Quick links**: My Stories, Cast Library, Settings, Help & Support, Sign Out. |
| **Interactions** | Edit display name inline. Tap CreditBadge → Credit Management. Tap connected account → re-authenticate or disconnect. Sign out → confirmation → return to Sign In. |
| **States** | |
| | *Free tier* — Subscription badge shows "Free — Preview Plan" with upgrade prompt. |
| | *Paid tier* — Subscription badge shows plan name + renewal date. "Manage Subscription" link. |
| | *Signing out* — Spinner on sign-out button. |
| **Navigation** | ← Dashboard (bottom nav). → Credit Management, Settings. |

---

### 16. Credit Management

| Attribute | Detail |
|-----------|--------|
| **Purpose** | View credit balance, purchase credit packs, and review transaction history. |
| **Persona** | All (paid features) |
| **Key Elements** | **Balance card**: Large display of current credit balance with animated counter. Separates free credits vs. purchased credits vs. subscription credits. **Credit packs**: Grid of available packs (Sample, Creator, Pro, Studio) with price and per-credit cost. "Best value" badge on Studio. **Transaction history**: Chronological list of credit additions (purchase, subscription renewal, referral bonus) and deductions (generation, regeneration, export). Each entry shows amount, description, date, and resulting balance. **Top-up quick action**: If balance is low, prominent "Top Up Now" card with recommended pack. **Subscription CTA**: "Save with a subscription" card comparing packs vs. subscription value (for free/pack users). |
| **Interactions** | Tap pack → purchase flow (Stripe/app store payment sheet). Tap subscription CTA → Subscription Management. Scroll transaction history. |
| **States** | |
| | *Balance healthy* — Green balance display. |
| | *Balance low (<10)* — Amber balance display, top-up card prominent. |
| | *Balance zero* — Red balance display, top-up card at top, "Generate" actions blocked app-wide. |
| | *Purchasing* — Payment sheet modal, spinner. |
| | *Purchase success* — Balance updates with animation, confirmation toast. |
| | *Purchase failed* — Error message with retry option. |
| **Edge Cases** | Stripe vs. in-app purchase routing based on platform. Credit packs vs. subscriptions — clearly delineated. Refund policy link in footer. |
| **Navigation** | ← Profile or Dashboard (via CreditBadge). → Subscription Management. |

---

### 17. Subscription Management

| Attribute | Detail |
|-----------|--------|
| **Purpose** | View current subscription, compare plans, upgrade/downgrade, manage billing details. |
| **Persona** | Paid users |
| **Key Elements** | **Current plan card**: Plan name, price, renewal date, credit allowance, features list. **Plan comparison**: Side-by-side or vertical cards for Creator / Pro / Studio. Each shows: price, credits/mo, features (checkmark list), "Current Plan" badge on active. **Upgrade/Downgrade button**: Triggers plan change with prorated calculation shown. **Billing info**: Payment method (card brand + last 4), billing address. "Update Payment Method" link. **Billing history**: List of past invoices with date, amount, status (paid/refunded), and PDF download link. **Cancel subscription**: Red text link at bottom with confirmation flow ("You'll lose access to [features] on [date]. Remaining credits expire on [date]."). |
| **Interactions** | Tap Upgrade → confirmation with proration detail → payment update if needed. Tap Downgrade → confirmation with effective date. Tap invoice → download PDF. Cancel → multi-step confirmation. |
| **States** | |
| | *Active subscription* — Plan card shows current. |
| | *Pending downgrade* — Banner: "Your plan changes to [Plan] on [date]." |
| | *Cancelled* — Banner: "Your subscription ends on [date]." Reactivate button. |
| | *Payment failed* — Alert banner with "Update Payment Method" CTA. |
| **Edge Cases** | Upgrade mid-cycle: prorated credit top-up. Downgrade mid-cycle: takes effect next billing period. Switching from credit packs to subscription: packs remain usable after subscription credits deplete. |
| **Navigation** | ← Credit Management or Profile. |

---

### 18. Settings

| Attribute | Detail |
|-----------|--------|
| **Purpose** | App configuration — notifications, privacy, storage, and account actions. |
| **Persona** | All |
| **Key Elements** | **Notification preferences**: Toggles for — Generation Complete, Export Ready, Credit Low, Team Activity (Phase 2), Product Updates. **Privacy**: Default story visibility (Private / Unlisted — Phase 3 adds Public). Data download (export all user data as JSON). **Storage**: Cache size with "Clear Cache" button. Download location preference. **Appearance**: Theme toggle (Light / Dark / System). **About**: App version, Terms of Service, Privacy Policy, Licenses. **Danger zone**: Delete Account (with multi-step confirmation and data deletion notice). |
| **Interactions** | Toggle switches. Clear cache → confirmation. Download data → generates export. Delete account → email confirmation + final warning. |
| **States** | |
| | *Cache clearing* — Spinner on clear button. |
| | *Data export generating* — Progress spinner, notification when ready. |
| | *Account deletion* — Multi-step: "Type DELETE to confirm" → email verification → final confirmation. |
| **Navigation** | ← Profile. |

---

### 19. Platform Publish

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Publish exported stories directly to connected social media platforms. Basic version in Phase 1, full scheduling in Phase 3. |
| **Persona** | Creators, Marketers |
| **Key Elements** | **Platform selector**: Grid of platform cards (TikTok, Instagram, YouTube). Each shows connection status (Connected / Not Connected). **Caption field**: Text input with character counter. **Hashtag suggestions**: Auto-suggested from story genre + dialogue keywords. **Schedule toggle** (Phase 3): On/Off with date/time picker. **Publish button**: Platform-specific styling. **Publish history**: Recent publishes with status (Published, Failed, Scheduled). |
| **Interactions** | Connect platform → OAuth flow. Write caption. Add hashtags. Publish now → progress → success/failure notification. |
| **States** | |
| | *Platform not connected* — "Connect [Platform] to publish directly." + OAuth button. |
| | *Publishing* — Progress indicator. |
| | *Published* — Success toast + link to view on platform. |
| | *Publish failed* — Error message with retry. |
| | *Scheduled* (Phase 3) — Shows in publish history with scheduled time. |
| **Edge Cases** | Platform token expired → re-authenticate prompt. Aspect ratio mismatch → auto-transcode warning. Rate-limited by platform → queued with estimate. |
| **Navigation** | ← Export & Share. |

---

## Phase 2 — Growth Screens

### 20. Model Selector

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Choose between Spotlight, Limelight, and Premiere models with capability descriptions and cost comparisons. |
| **Persona** | All (paid users for Limelight/Premiere) |
| **Key Elements** | **Model cards**: Three cards (Spotlight, Limelight, Premiere) with: model name, one-line strength description, capability tags (e.g., "Fast turnaround", "Expressive faces", "Cinematic quality"), estimated speed (e.g., "~30 sec per scene"), per-segment credit cost, sample output thumbnail. **Auto-recommend badge**: System suggests a model based on story characteristics. **Comparison toggle**: Side-by-side view of two models. **Select button**: Sets model for the story. |
| **Interactions** | Tap model card → select (radio behavior). Compare toggle → side-by-side cards. Free-tier: Limelight and Premiere locked with upgrade prompt. Creator: Premiere locked with upgrade prompt. |
| **States** | |
| | *All available* (Pro/Studio) — Three cards selectable. |
| | *Limited access* (Free) — Spotlight only; Limelight/Premiere show upgrade prompt. |
| | *Partial access* (Creator) — Spotlight + Limelight selectable; Premiere shows upgrade prompt. |
| | *Selected* — Card highlighted with Dramatic Crimson border. |
| **Navigation** | ← New Story Setup. Returns to Story Setup with model selection applied. |

---

### 21. Team Workspace

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Manage team members, shared stories, and role-based access for collaborative creation. |
| **Persona** | Marketers, Indie Devs |
| **Key Elements** | **Team members list**: Avatar, name, role badge (Owner / Editor / Viewer), last active timestamp. **Invite button**: Opens invite form — email + role selector. **Pending invites**: List of unaccepted invites with resend/cancel options. **Shared stories**: Grid of stories accessible to the team with owner label. **Shared cast library**: Characters marked as "Team" visible to all members. **Activity feed**: Recent actions (who edited what, comments added, segments generated). |
| **Interactions** | Invite member → send email invite. Change role → dropdown per member. Remove member → confirmation. Tap story → Story Detail. Tap character → Character Detail. |
| **States** | |
| | *No team* (Pro) — "Invite up to 3 collaborators." |
| | *Team active* — Members, stories, activity shown. |
| | *At member limit* — Invite button disabled with upgrade prompt. |
| | *Pending invite* — Badge on member row. |
| **Navigation** | ← Dashboard or Profile. → Story Detail, Character Detail. |

---

### 22. Comment & Review

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Leave timestamped feedback on specific scenes or dialogue lines during collaborative review. |
| **Persona** | Collaborators (Marketers, Indie Dev teams). |
| **Key Elements** | **Scene/segment player**: VideoPlayer with comment markers on the timeline. **Comment thread**: Below the player, chronological list of comments. Each comment: avatar, name, timestamp (links to video position), text, reply button, resolve button. **Comment input**: Text field + "Attach to current timestamp" toggle + Post button. **Resolution filter**: All / Unresolved / Resolved toggle. |
| **Interactions** | Tap a comment → video scrubs to that timestamp. Post comment → appears in thread. Reply → nested thread. Resolve → comment collapses, filter updates. |
| **States** | |
| | *No comments* — "No feedback yet. Tap the timeline to leave a comment." |
| | *Active review* — Thread with unresolved comments. |
| | *All resolved* — "All feedback addressed." |
| **Navigation** | ← Scene Studio or Team Workspace. |

---

## Phase 3 — Advanced Screens

### 23. Multi-Language Dubbing

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Generate alternate language versions of a story with translated dialogue, preserved voice characteristics, and adapted lip-sync. |
| **Persona** | Educators, Indie Devs |
| **Key Elements** | **Original language badge**: Shows source language. **Language selector**: Multi-select dropdown or grid of 50+ languages. Search by language name. **Dub preview**: Per-language, per-segment preview — select language + segment to watch dubbed version. **Voice preservation toggle**: "Match original character voices in new language" (on by default). **Lip-sync quality indicator**: Per-language quality score. **CostPreview**: Credits per language (1 credit per segment per language). **Generate All button**: Starts dubbing for selected languages. **Export per language**: Download individual language tracks or multi-track video. |
| **Interactions** | Select languages. Preview dubbed segments. Regenerate per language if quality is poor. Export dubbed versions. |
| **States** | |
| | *No languages selected* — Selector prominent. |
| | *Dubbing in progress* — Progress per language. |
| | *Dubbing complete* — Per-language preview available. |
| | *Quality warning* — Some languages show low lip-sync score, with regenerate suggestion. |
| **Edge Cases** | Available on Studio plan only. Features like dubbing and lip-sync adaptation require Studio tier. |
| **Navigation** | ← Export & Share. |

---

### 24. Branching Dialogue Editor

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Define dialogue choice points where character responses create alternate story branches. Visual tree editor for non-linear narratives. |
| **Persona** | Storytellers, Indie Devs |
| **Key Elements** | **Branch tree visualization**: Horizontal tree diagram showing the main story line with branches at choice points. Each node = a scene/segment. **Choice point editor**: At a branch point — define the choice text, which character delivers it, and what the two (or more) branches lead to. **Branch preview**: Tap a branch to preview that path's scenes. **Branch management**: Add branch, delete branch, reorder branches. **Interactive mode toggle**: "Export as interactive story" — generates viewer-facing choice UI. **Branch generation**: Generate all branches or generate individually. Cost shown per branch. |
| **Interactions** | Tap node → edit that scene. Tap branch point → define choice. Drag to reorganize branches. Preview individual paths. Generate branches. |
| **States** | |
| | *Linear story* — Single path shown, "Add Branch Point" CTA. |
| | *Branch point defined* — Tree splits, branches shown as parallel paths. |
| | *Branches generating* — Progress per branch. |
| | *Interactive preview* — Simulated viewer experience with choice buttons. |
| **Navigation** | ← Scene Studio. → Scene Studio (with branches factored into plan). |

---

### 25. API & Enterprise

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Manage API keys, view usage analytics, configure SSO, and access white-label settings for enterprise customers. |
| **Persona** | Enterprise, Indie Devs (API access) |
| **Key Elements** | **API Keys section**: List of active keys (name, created date, last used, status). Create new key (with name + permissions scope). Revoke key. **Usage dashboard**: Graphs — API calls/day, credits consumed via API, error rate, latency p50/p95. Date range picker. **Webhook configuration**: URL endpoint, event types subscribed, delivery status. **SSO configuration** (Enterprise): SAML/OIDC metadata upload, domain verification, enforced SSO toggle. **White-label settings** (Enterprise): Custom watermark upload, branded export footer, custom color override. |
| **Interactions** | Create/revoke API keys. View usage graphs. Configure webhooks. Upload SSO metadata. Set white-label assets. |
| **States** | |
| | *No API keys* — "Create your first API key to integrate Dramatix into your workflow." |
| | *Keys present* — Table with status indicators. |
| | *SSO not configured* — Setup wizard with provider-specific instructions. |
| **Navigation** | ← Settings. Accessible only for Studio/Enterprise tier users. |

---

## Modal Sheets & Overlays

These transient UI surfaces appear across multiple screens.

| Overlay | Trigger | Content |
|---------|---------|---------|
| **Credit Top-Up Sheet** | Low credit banner, CreditBadge tap, blocked action | Mini version of Credit Management — balance, recommended pack, quick purchase button. |
| **Regenerate Options Sheet** | Regenerate button on Scene Studio | Three options: "Scene Image Only (0.2 credits)", "Video Only (0.5 credits)", "Full Regeneration (1 credit)". Radio selection + Confirm. |
| **CharacterPicker Sheet** | Character selection on Scene Planner, Scene Studio | Grid of character avatars with checkmarks. Multi-select. "Done" applies selection. |
| **Story Picker Sheet** | "Import to Story" on Cast Library | Scrollable list of user's stories. Tap to select → character added to that story. |
| **Confirmation Dialog** | Delete actions, Cancel generation, Sign out, Discard draft | Standard dialog with title, body, Cancel + Destructive action buttons. |
| **Credit Deduction Dialog** | "Generate Scene" tap | Shows cost breakdown, current balance, balance after generation. "Generate" or "Cancel". |
| **Plan Comparison Sheet** | Upgrade prompts throughout the app | Side-by-side plan cards. "Upgrade Now" per plan. |
| **Video Full-Screen** | Tap VideoPlayer | Immersive full-screen playback with controls overlay. |

---

## Responsive Considerations

Dramatix is mobile-first (Flutter for iOS/Android). A responsive web app is planned for Phase 3.

### Mobile (Primary Target)
- All screens designed for portrait orientation (9:16).
- Video playback supports landscape rotation.
- Bottom navigation shell (4 tabs) for primary destinations.
- Wizard screens use full-width cards with vertical scroll.
- Bottom sheets for pickers and overlays.
- Swipe gestures for navigation (back, segment changes).

### Tablet (Phase 3 Web App)
- Dashboard: multi-column layout — recent stories + templates + cast library side-by-side.
- Scene Studio: two-pane — scene selector + character list on left, dialogue script + preview on right.
- Export & Share: larger video player, scene thumbnails in a sidebar.
- Team Workspace: member list + activity feed split view.
- Branching Editor: full-canvas tree visualization.

### Web (Phase 3 Web App)
- Full responsive Flutter web build.
- Keyboard shortcuts for power users (e.g., `Ctrl+Enter` to generate).
- Drag-and-drop for reference image upload.
- Deep linking for shared stories (`dramatix.com/story/[id]`).

---

## Navigation Patterns

| Pattern | Usage |
|---------|-------|
| **Bottom Navigation** | App shell: Dashboard, My Stories, Cast Library, Profile (always visible). |
| **Wizard (Step-by-Step)** | Story creation flow: Setup → Characters → Scene Outline → Scene Studio. Back/Next buttons, progress indicator. |
| **Push Navigation** | Detail screens (Story Detail, Character Detail) pushed onto nav stack. Back button returns. |
| **Modal Sheets** | Quick actions (regenerate options, character picker, credit top-up) and the Generate Scene modal with cost preview + export. Dismissible by swipe or tap-outside. |
| **Swipe Navigation** | Within Scene Studio, swipe left/right on the dialogue area to navigate between scenes. Velocity-based detection. |
| **End Drawer** | Scene list, character picker, and scene details accessible via info button in Scene Studio AppBar. Slides in from right at 78% screen width. |
| **Deep Link** | Shared story URLs open directly into Story Detail. |

---

## Screen State Checklist

Every screen must handle these states. Use this as an implementation checklist.

| State | Requirement |
|-------|-------------|
| **Loading** | Skeleton placeholders, not blank screens. No interaction possible on loading elements. |
| **Empty (first use)** | Branded illustration + encouraging copy + clear CTA. Never a blank list. |
| **Empty (filtered)** | Explain *why* it's empty ("No stories match this filter") + clear filter action. |
| **Populated** | Normal state. All interactive elements functional. |
| **Error** | Inline error message with actionable guidance, not raw error codes. Retry button where applicable. |
| **Offline** | Cached content shown where possible. Non-cached actions show offline banner with retry when reconnected. |
| **Permission Denied** | Clear explanation of what's needed (e.g., "Camera access required to upload a reference image") + Settings link. |
| **Credit Exhausted** | Blocked actions show cost + "Top up credits to continue" with quick top-up flow. Never a silent failure. |
| **Rate Limited** | "You're generating quickly! Please wait [X seconds]." Countdown timer. |
| **Tier Upgraded** | Celebration toast/animation when user upgrades. Feature unlocks highlighted on next visit. |

---

## Related Documents

| Document | Relevance to Screens |
|----------|---------------------|
| [User Flow](user_flow.md) | End-to-end journeys that screens must support |
| [Branding](branding.md) | Voice, tone, color palette, and copy style for every screen |
| [Features](features.md) | Feature set that screens expose |
| [Monetization](monetization.md) | Credit display, purchase flows, tier gating across screens |
| [Architecture](architecture.md) | WebSocket events, API calls behind screen states |
| [Roadmap](roadmap.md) | Phase delivery order matching screen priorities |
| [User Personas](user_personas.md) | Who each screen is designed for |
