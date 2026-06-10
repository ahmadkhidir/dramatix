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

    subgraph StoryChoice["Story Creation — Two Paths"]
        NEW_STORY["New Story Setup<br/>(Path Selection)"]
        AI_INPUT["AI Story Input"]
        AI_REVIEW["AI-Generated<br/>Story Review"]
    end

    subgraph StoryHub["Story Hub — Story Detail is central"]
        STORY_DETAIL["Story Detail"]
        CHAR_CREATE["Character Creator"]
        REL_MAPPER["Relationship Mapper"]
        SCENE_STUDIO["Scene Studio<br/>(Dialogue + Generate + Scene Mgmt)"]
    end

    subgraph ExportFlow["Export & Share"]
        EXPORT["Export & Share"]
        PLATFORM_PUB["Platform Publish"]
    end

    subgraph LibraryViews["Library Detail Views"]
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

    NEW_STORY --> STORY_DETAIL
    NEW_STORY --> AI_INPUT
    AI_INPUT --> AI_REVIEW
    AI_REVIEW --> STORY_DETAIL
    STORY_DETAIL --> CHAR_CREATE
    STORY_DETAIL --> REL_MAPPER
    STORY_DETAIL --> SCENE_STUDIO
    CHAR_CREATE --> STORY_DETAIL
    CHAR_CREATE --> REL_MAPPER
    REL_MAPPER --> STORY_DETAIL
    REL_MAPPER --> SCENE_STUDIO
    SCENE_STUDIO --> STORY_DETAIL
    SCENE_STUDIO --> CHAR_CREATE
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

> **Key**: Solid lines = Phase 1 primary navigation. Dashed lines = Phase 2/3 additions. Story Detail is the central hub — Characters and Scene Studio are accessible from it and navigate back to it.

---

## Screen Inventory

| # | Screen | Phase | Priority | Primary Persona |
|---|--------|-------|----------|-----------------|
| 1 | Splash | 1 | P0 | All |
| 2 | Sign In / Sign Up | 1 | P0 | All |
| 3 | Onboarding Wizard | 1 | P1 | First-time users |
| 4 | Dashboard | 1 | P0 | All |
| 5 | Template Gallery | 1 | P1 | Creators, Parents |
| 6 | New Story Setup (Path Selection) | 1 | P0 | All |
| 7 | AI Story Input | 1 | P1 | All |
| 8 | AI-Generated Story Review | 1 | P1 | All |
| 9 | Character Creator | 1 | P0 | All |
| 10 | Relationship Mapper | 1 | P0 | All |
| 11 | Scene Studio | 1 | P0 | Storytellers, Writers |
| 12 | Export & Share | 1 | P1 | Creators, Marketers |
| 13 | My Stories | 1 | P0 | All |
| 14 | Story Detail | 1 | P1 | All |
| 15 | Cast Library | 1 | P0 | All |
| 16 | Character Detail | 1 | P1 | All |
| 17 | Profile | 1 | P1 | All |
| 18 | Credit Management | 1 | P0 | All (paid) |
| 19 | Subscription Management | 1 | P1 | Paid users |
| 20 | Settings | 1 | P1 | All |
| 21 | Platform Publish | 1 | P2 | Creators, Marketers |
| 22 | Model Selector | 2 | P0 | All |
| 23 | Team Workspace | 2 | P1 | Marketers, Indie Devs |
| 24 | Comment & Review | 2 | P2 | Collaborators |
| 25 | Multi-Language Dubbing | 3 | P1 | Educators, Indie Devs |
| 26 | Branching Dialogue Editor | 3 | P2 | Storytellers, Indie Devs |
| 27 | API & Enterprise | 3 | P2 | Enterprise, Indie Devs |

---

## Shared Components

These reusable widgets appear across multiple screens. They are described here once and referenced by name in screen entries.

| Component | Description | Used On |
|-----------|-------------|---------|
| **CreditBadge** | Small pill showing current credit balance. Tapping opens Credit Management. | Dashboard, Scene Studio, navbar |
| **CharacterCard** | Compact card with avatar thumbnail, name, and voice/role summary. Swipe to expand. | Cast Library, Scene Studio, Story Detail |
| **CharacterPicker** | Bottom sheet grid of available characters for a story. Multi-select with confirmation. | Scene Studio (scene form modal) |
| **SceneStatusBadge** | Colored indicator per scene: gray (pending), blue (running), green (complete), red (failed), amber (stale — needs regeneration). | Scene Studio, Story Detail |
| **ModelChip** | Small label showing selected model name (Spotlight/Limelight/Premiere) with cost indicator. | New Story Setup, Scene Studio |
| **VideoPlayer** | Reusable inline player with play/pause, scrub bar, and time display. Accepts R2 URL or local cache path. | Scene Studio, Story Detail, Export |
| **DialogueLine** | A single line in the script editor — speaker label, text, emotional annotation tag, pause control. | Scene Studio |
| **SceneCard** | Collapsible card showing scene index, thumbnail, setting summary, character count, duration, and status badge. | Story Detail, Scene Studio |
| **CostPreview** | Small breakdown showing estimated credits for an action, with model multiplier if applicable. | Scene Studio (generate modal), Dubbing |
| **EmptyState** | Illustration + headline + body text + CTA. Used for empty lists throughout. | My Stories, Cast Library, Template Gallery |
| **RelationshipGraph** | Directed graph visualization of character relationships. Nodes = character avatars, edges = directional description labels. Supports tap-to-select, edit, and delete interactions. | Relationship Mapper |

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

### 6. New Story Setup — Path Selection

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Choose between two story creation paths: the **Guided Wizard** (step-by-step setup) or **AI Generate Story** (free-form input → AI-parsed structure). Also serves as the standard story setup for the guided path. |
| **Persona** | All |
| **Key Elements** | **Path selection cards** (two large tappable cards at the top): **"Guided Wizard"** card — icon: construction/blueprint, title: "Build Step by Step", description: "Set up your story step by step — define the premise, cast characters, and write dialogue." **"AI Generate Story"** card — icon: auto_awesome/sparkles, title: "Generate from Idea", description: "Tell us your story idea in your own words. AI will shape it into characters, scenes, and dialogue. You review and refine." Secondary CTA: "Start from Template" → Template Gallery. |
| | **Guided Wizard form** (shown when Guided Wizard card is selected): **Title field**, **Premise field**, **Cover image** (optional): Large tappable area with camera icon. Three states: empty placeholder, uploaded photo, or auto-generated image. **"Generate Cover" button**: Auto-creates a cinematic cover still from the story premise, genre, and character descriptions (0.5 credits). **Genre selector**: Chip row — Drama, Comedy, Adventure, Romance, Mystery, Thriller, Sci-Fi, Fantasy, Historical, Custom. **Audience selector**: Chip row — General, Kids, Teens, Adults. **ModelChip**: Shows Spotlight (Phase 1). **Aspect ratio**: Segmented control — 9:16 (vertical), 16:9 (horizontal), 1:1 (square). Free tier: 16:9 and 1:1 locked with upgrade prompt. **Language**: Dropdown (English default). **Create Story button**: "Create Story" saves the project and navigates to Story Detail. |
| | **AI Generate Story form** (shown when AI Generate card is selected): Large multi-line text area with placeholder: "Describe your story idea in your own words. The more detail you provide, the better the result. Include characters, setting, plot points, dialogue snippets — anything you have in mind." Character counter with "minimum 50 characters" guidance. **"Generate Story" button**: Calls `POST /api/v1/stories/ai-generate` — shows spinner during processing. |
| **Interactions** | Tap a path card to select it (radio behavior). Guided Wizard: all fields optional except title. AI Generate: text area required (min 50 chars). Back exits (confirmation dialog if content entered in either path). |
| **States** | |
| | *Path selection* — Two cards side by side, neither selected. |
| | *Guided Wizard selected* — Standard form visible. |
| | *AI Generate selected* — Text area visible. |
| | *AI Generating* — Spinner with progress message ("AI is reading your story...", "Building characters...", "Writing scenes...", "Done!"). |
| | *AI Generation error* — Inline error message with retry option. |
| | *Pre-filled (from template)* — Fields populated from template. |
| | *Validation error* — Title field shows "Give your story a title" if left empty on Create Story tap. |
| **Navigation** | ← Dashboard or Template Gallery (back). → Story Detail (Guided Wizard) or AI-Generated Story Review (AI Generate). |

---

### 7. AI Story Input

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Provide a free-form text area for the AI Batch Story Generation path. Users describe their story idea in natural language — the AI parses it into structured data (story, characters, relationships, scenes, dialogue). No media is generated. |
| **Persona** | All |
| **Key Elements** | **Header**: "Tell Us Your Story Idea" with subtext: "Describe your story however you like — we'll shape it into characters, scenes, and dialogue." **Large text area**: Multi-line input filling most of the screen. Placeholder: "Your story idea... (e.g., 'A retired detective runs a small bookshop in Paris. One day, a mysterious package arrives...')". **Character count**: "X characters (minimum 50 recommended)" below the text area. **Tip card**: Collapsible card with writing prompts: "Try including: Who are the characters? Where does it take place? What happens? How do characters feel about each other? Any key dialogue moments?" **"Generate Story" button**: Full-width, Dramatic Crimson, `auto_awesome` icon. Tapping calls `POST /api/v1/stories/ai-generate`. Shows loading spinner with progress steps. **Back button**: Returns to Path Selection screen (confirmation dialog if text entered). |
| **Interactions** | Type free-form story description. Tap Generate → spinner with progress steps. Progress messages cycle: "Reading your story...", "Building characters...", "Defining relationships...", "Writing scenes...", "Crafting dialogue...", "Almost there!". |
| **States** | |
| | *Empty* — Placeholder text in text area, tip card visible, Generate button disabled. |
| | *Text entered* — Generate button enabled. Tip card collapses as user types. |
| | *Generating* — Full-screen loading overlay with animated progress steps. Cancel button (returns to input, no data lost). |
| | *Generation complete* — Navigates to AI-Generated Story Review. |
| | *Generation error* — Inline error message: "We couldn't parse your story. Try adding more detail about characters and scenes." Retry button. |
| | *Empty response* — "The AI didn't generate enough content. Try providing more detail about your story." |
| **Edge Cases** | Very short input (<50 chars) — warning: "For best results, add more detail about your characters and plot." Very long input (>10K chars) — character counter turns amber. Network timeout — retry button. |
| **Navigation** | ← New Story Setup (Path Selection). → AI-Generated Story Review. |

---

### 8. AI-Generated Story Review

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Review the AI-generated story structure after batch generation. Shows all parsed elements — story metadata, characters, relationships, scenes with dialogue — in structured form. User can edit any element or regenerate. Then proceeds to manual media generation per scene. |
| **Persona** | All |
| **Key Elements** | **Success banner**: "Your story is ready! Review and refine before generating media." at the top. **Story summary card**: Collapsible showing title, premise, genre, audience, model, aspect ratio. "Edit" button → reopens AI Story Input pre-filled. **Characters section**: Horizontal scrollable CharacterCards (avatar, name, role). Tap → Character Creator for that character. "Regenerate Cast" button. **Relationships section**: List of relationship edges (e.g., "Elena → Marco: mentors", "Marco → Elena: admires"). Tap → Relationship Mapper. "Regenerate Relationships" button. **Scenes section**: Vertical list of scene cards. Each shows: index, title, setting_description, character count, line count, duration estimate. Tap → expand to see full dialogue script. "Edit" button per scene → opens Scene Studio with that scene selected. **"Regenerate All" button**: In header — re-runs AI generation with current text (replaces everything). **"Start Building" button**: Full-width, Dramatic Crimson — saves all elements and navigates to Story Detail (hub). No media generation yet — user triggers per-scene media in Scene Studio. |
| **Interactions** | Tap any element → edit using respective screen. Tap Regenerate → re-calls AI generation API with original text. Scenes section scrollable. Individual edit buttons per section. |
| **States** | |
| | *Reviewing* — All sections shown, editable. |
| | *Editing character* — Navigates to Character Creator. Returns to review on save. |
| | *Editing relationship* — Navigates to Relationship Mapper. Returns to review on save. |
| | *Editing scene* — Navigates to Scene Studio with that scene selected. Returns to review on save. |
| | *Regenerating* — Full-screen loading overlay with progress. |
| | *Regeneration complete* — Review screen refreshed with new data. |
| | *Empty section* — "No characters were generated. Try adding more character details." with retry. |
| **Edge Cases** | AI generates 0 characters or 0 scenes → warning: "The AI couldn't find enough detail. Try a more detailed story description." User edits and returns → review screen updates to reflect changes. |
| **Navigation** | ← AI Story Input (back). → Story Detail (via "Start Building"). → Character Creator, Relationship Mapper, Scene Studio (for editing). |

---

### 9. Character Creator

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Define each character's visual appearance, voice, and personality. Character relationships are handled separately in the Relationship Mapper. Characters can be saved to the cast library for reuse. Accessed from Story Detail (Cast section) or Scene Studio (end drawer character tap). |
| **Persona** | All |
| **Key Elements** | **Generate Characters button**: `OutlinedButton` with StageGold color and `auto_awesome` icon. Appears in the empty state ("No characters yet") and above the character form when below the 4-character limit. Tapping calls the auto-generate API (`POST /api/v1/characters/auto-generate`) which builds an LLM prompt from the story premise/genre and returns character profiles. **Character list**: Horizontal scrollable row of character avatars (add new card at the end). Tapping a character selects it for editing. **Character form** (for selected character): **Name** field. **Visual attributes**: Text description + "Generate Reference Image" button. Reference image grid (up to 3 slots — tap to upload from gallery/camera or auto-generate). **Voice attributes**: Tone selector (warm, sharp, soft, booming, raspy, etc.), accent dropdown, pitch slider, pace slider. **Personality traits**: Multi-select chip row (confident, anxious, sarcastic, nurturing, cold, etc.) + free-text field. **Delete character**: Remove from story (not from cast library). **Add Character**: "+" card at end of character row. MVP limit: 1-4. **Save to Cast Library** toggle. **Next-step prompt**: "Characters created? Now define how they relate to each other." with "Map Relationships" button → Relationship Mapper. |
| **Interactions** | Tap character avatar → load form. Tap "+" → new blank character. Upload reference images from gallery/camera. Auto-generate reference image (consumes 0.2 credits). Swipe character card to delete. |
| **States** | |
| | *No characters yet* — "No characters yet. Every story needs a cast." with "Add First Character" and "Generate Characters" CTAs. |
| | *1-3 characters* — Character row + form for selected character. "Generate Characters" button visible above the form (calls auto-generate API; enforces 4-char limit). "Map Relationships" prompt appears below character row when 2+ characters exist. |
| | *1-4 characters* — Character row + form for selected character. |
| | *MVP limit (4)* — "+" card disabled with tooltip: "Free tier supports up to 4 characters." "Generate Characters" button hidden. |
| | *Generating characters* — "Generate Characters" button shows spinner; character list shows skeleton cards. |
| | *Generation error* — Inline error message with retry option. |
| | *Reference image generating* — Slot shows skeleton with spinner. |
| | *Reference image ready* — Thumbnail with tap-to-view-full option. |
| **Edge Cases** | At least 1 character required to generate scenes. Auto-generated ref image fails → slot shows retry button. User navigates back → character data preserved in draft. |
| **Navigation** | ← Story Detail or Scene Studio. → Relationship Mapper (via "Map Relationships" button), Story Detail (on done), or Scene Studio (via end drawer). |

---

### 10. Relationship Mapper

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Define directional relationships between characters in a story. Displayed as a directed graph — nodes are characters, edges describe the dynamic. Relationships are story-scoped and feed into the continuity engine for richer character dynamics during generation. |
| **Persona** | All |
| **Key Elements** | **Relationship graph**: Visual directed graph layout. Character avatars as nodes. Directed edges (arrows) between nodes with description labels on each edge. Tap an edge to see full description, edit, or delete. **Character list panel**: Vertical list of all characters in the story (tappable). Selecting a character highlights its outgoing edges. **Add Relationship** button: Opens a bottom sheet form — source character (pre-selected if a character is tapped), target character selector (dropdown of other characters), description field (free-text, max 500 chars), "Add" button. **Edge display**: Each relationship shown as a card in a list below the graph — "Character A → Character B: description". Swipe to delete. **"Generate Relationships" button**: `OutlinedButton` with StageGold and `auto_awesome` icon. Calls `POST /api/v1/stories/{story_id}/relationships/auto-generate` — AI builds relationships from story premise + character profiles. **Empty state**: "Map how your characters relate to each other. These dynamics will bring your scenes to life." with "Generate Relationships" CTA. |
| **Interactions** | Tap edge → view/edit/delete. Tap character node → select as source for new relationship. Tap "Add Relationship" → bottom sheet form. Tap "Generate Relationships" → calls API, shows spinner, populates graph. Swipe relationship card → delete. Long-press relationship card → edit description. |
| **States** | |
| | *Empty (0 relationships)* — Empty state with "Generate Relationships" CTA. Graph shows character nodes with no edges. |
| | *1+ relationships* — Graph with edges. Relationship list below. |
| | *Generating relationships* — Spinner on Generate button. Graph shows skeleton edges. |
| | *Generation error* — "Couldn't generate relationships. Try adding more character details." with retry. |
| | *No relationships possible* (0-1 characters) — Banner: "Add more characters to define relationships." |
| **Edge Cases** | 0 characters in story — disabled with message: "Cast characters first, then map their relationships." 1 character — "Add more characters to define relationships." Duplicate (same from/to pair) — inline error: "This relationship already exists." |
| **Navigation** | ← Story Detail or Character Creator. → Story Detail (on done) or Scene Studio (via "Continue to Scenes" prompt). |

---

### 11. Scene Studio — Builder + Scene Management

| Attribute | Detail |
|-----------|--------|
| **Purpose** | The central creative workspace that combines dialogue editing, generation, and **full scene management** — all in one view. Replaces the former separate Scene Planner, Dialogue Editor, Story Review, Generation Progress, and Preview screens. The main canvas shows only the active scene's dialogue editor. Swipe left/right to navigate between scenes. An **end drawer** (info button) provides complete scene management: draggable scene list with edit buttons, Auto-Plan, Add Scene, split/merge/delete, character quick-switch (tap to open Character Creator), and scene details. Scene editing (add/edit) opens in a **bottom modal** form. Generation + Export open in a separate bottom modal. Accessed from Story Detail. |
| **Persona** | Storytellers, Writers (heaviest use). |
| **Key Elements** | **AppBar**: Back button (→ Story Detail), scene counter ("Scene 2 of 4"), info button (opens end drawer). **Scene indicator**: Current scene title + setting_description with ← → chevrons. **Dialogue area** (full remaining height): Vertical scrollable list of DialogueLine components with speaker/emotion/pause controls. **Swipe navigation**: Swipe left/right on dialogue area to switch scenes. **Bottom bar**: Live duration estimate, Add Line, Save (conditional), Generate Scene. **End drawer** (info button): **(1) Action bar**: Auto-Plan + Add Scene buttons. **(2) Draggable scene list**: ReorderableListView with ≡ drag handles, ✏️ edit button (opens form modal), ⋮ popup menu (split/merge/delete), tap to switch. **(3) Characters**: Current scene cast, tap to open Character Creator for that character. **(4) Scene Details card**: Polished card with setting_description, color-coded mood chip, transition flow (In → Out), metric cards for duration + lines. **Scene form modal**: Bottom sheet with title, location, time, mood, character FilterChips, transitions, direction notes, Save button. Opens for both Add and Edit. **Generate modal**: Bottom sheet with **fixed header** (scene badge, title, swipe chevrons, three small action buttons — **Merge All**: concatenates scenes + bakes in subtitles / **Watch Full**: preview merged video / **Export**: download or share finished video) and **swipeable PageView body** where each page shows per-scene cost breakdown (Stage 1/Stage 2/continuity/total), Start Generation button, and generation progress placeholder. Swipe left/right to view generation details for adjacent scenes. |
| **Interactions** | Write dialogue per scene. Swipe left/right to switch scenes. Open drawer → manage scenes (drag reorder, add, edit, auto-plan, split, merge, delete), quick-switch speakers, view details. Tap Generate Scene → cost preview + generation. Tap scene card in Story Detail → opens Scene Studio with that scene selected (`?sceneId=` deep-link). |
| **States** | As previously documented plus: *End drawer open*, *Scene form modal open*, *Generate modal open*. See full state list below. |


| **States** | |
| | *Scene pending (no dialogue)* — "Write the first line. Who's speaking?" with Add First Line CTA. Empty scene shows chevrons in scene indicator. |
| | *Dialogue written, not generated* — Script visible, duration shown, Generate button active. |
| | *Generating (Stage 1)* — Placeholder in the bottom modal (TODO S-1.11). |
| | *Generating (Stage 2)* — Placeholder in the bottom modal (TODO S-1.11). |
| | *Generation complete* — Future: Watch Full button active in generate modal; opens video player overlay. |
| | *Generation failed* — Future: error message with retry option. |
| | *Scene stale (downstream flagged)* — Future: SceneStatusBadge amber with tooltip in end drawer. |
| | *Balance insufficient* — Generate button disabled, "Need X more credits" with quick top-up CTA. |
| | *Scene with 0 characters* — "This is an establishing shot. No dialogue needed." Skip dialogue, generate scene image only, no Stage 2. |
| | *End drawer closed* — Default. Dialogue area fills the screen. |
| | *End drawer open* — 78% screen width drawer shows scenes, characters, and scene details. |
| | *Generate modal open* — Bottom sheet with cost preview, generation button, Merge All / Watch Full / Export action buttons. Dismissible by swipe down. |
| **Edge Cases** | Character removed from scene after dialogue written → speaker selector shows warning. Inserting scene between generated scenes → downstream scenes flagged stale. Swipe past first/last scene → no action. Unsaved changes → confirmation dialog. Free tier: max 5 scenes. Scene with 0 characters = establishing shot (no dialogue). **Cannot access Scene Studio if story has 0 characters** — user is directed to create characters first. |
| **WebSocket Events** | `generation:status`, `scene:preview`, `scene:complete`, `generation:error`, `credit:update`. (All future — Slice 1.11). |
| **Navigation** | ← Story Detail (back). → Export & Share (via generate modal Export button). End drawer, scene form modal, generate modal — all within Scene Studio. |

#### Why the Consolidation?

The previous design separated scene management across multiple screens (Scene Planner, Dialogue Editor, Story Review, Generation Progress). **Scene Studio** consolidates everything:

| Benefit | Why It Matters |
|---------|---------------|
| **Self-contained** | Scene management (add, edit, reorder, auto-plan, split, merge, delete) is in the end drawer — no need to leave the writing surface. Characters accessible by tapping in end drawer → opens Character Creator. |
| **Immediate feedback** | Users see Scene 1's output before writing Scene 2. |
| **Better cost control** | Generate and pay for one scene at a time. Cost preview in bottom modal before committing credits. |
| **Reduced context switching** | Dialogue, scene info, characters, and export are accessible without navigating between screens. |
| **Natural creative flow** | Storytellers develop scenes sequentially, swiping between them — the tool matches the creative process. |
| **Deep-linked** | Tapping a scene card in Story Detail opens Scene Studio with that scene selected (`?sceneId=`). |
| **Story Detail hub** | Story Detail is the central hub — navigate to Characters or Scene Studio from here, and back again. |

---

### 12. Export & Share

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Download, share, or publish the finished video — already rendered by Merge All at the story's chosen aspect ratio and resolution. No configuration needed at this stage. |
| **Persona** | Creators, Marketers |
| **Key Elements** | **Video preview card**: Thumbnail of the final merged video with duration and file size. **Aspect ratio badge**: Shows the story's chosen ratio (9:16, 16:9, or 1:1) — non-editable. **Download button**: Saves the video file to device storage. **Share button**: Opens native OS share sheet (copy link, share to apps). **Platform Publish button**: Opens Platform Publish screen for direct posting to connected TikTok, Instagram, or YouTube accounts (Phase 1 basic, Phase 3 advanced). **Audio-only extract**: Secondary option to download MP3 of the dialogue track. **Scene downloads**: Secondary option to download individual scene videos. |
| **Interactions** | Tap Download → device save dialog. Tap Share → native share sheet. Tap Platform Publish → push to Platform Publish screen. |
| **States** | |
| | *Downloading* — Progress bar on Download button. |
| | *Ready* — Download + Share + Publish buttons active. |
| | *Download failed* — "Couldn't save. Check storage and try again." |
| **Edge Cases** | Large files (20+ scenes) may take longer to download — show estimated time. Platform tokens expired → re-authenticate prompt. |
| **Navigation** | ← Story Detail (back). → Export & Share (via generate modal). |

---

### 13. My Stories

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

### 14. Story Detail

| Attribute | Detail |
|-----------|--------|
| **Purpose** | View and manage a single story — play the full video, inspect scenes, edit, or duplicate. |
| **Persona** | All |
| **Key Elements** | **Cover image**: Hero image at the top of the screen — either the user-set cover, the auto-generated cover, or the first scene image. Tapping opens options: "Change Cover" (upload new), "Generate Cover" (0.5 credits, if premise/genre available), or "Use Scene Image" (revert to first scene image). **Header**: Story title, status badge, credit cost, last-modified date. **Action bar** (chips): Edit Story (reopens New Story Setup pre-filled), Cast Characters, Generate Cast, **Map Relationships** (only enabled when 2+ characters exist), Duplicate, Delete — plus context-sensitive chips (Play Full Story / Export for ready stories, Review Issues for failed). **Cast section**: Horizontal scrollable CharacterCards fetched via `CharacterRepository.listByStory()`. Each card shows name, role, voice summary, and avatar thumbnail. Tap a card → Character Detail. **Scenes section** with "Studio" header action → opens Scene Studio. Tapping a SceneCard opens it in Scene Studio with that scene selected (`?sceneId=`). **Constraint**: If the story has 0 characters, the "Studio" action and individual scene cards are disabled — a banner reads: "Cast at least one character before writing scenes." The "Cast Characters" and "Generate Cast" CTAs are promoted. **Credit breakdown**: Credits spent on this story. |
| **Interactions** | Play Full Story → inline VideoPlayer of concatenated video. Edit Story → reopens New Story Setup pre-filled with current values. "Cast Characters" action chip → navigate to Character Creator screen for this story. "Generate Cast" action chip → calls auto-generate API (`POST /api/v1/characters/auto-generate`) with loading state. "Map Relationships" action chip → navigate to Relationship Mapper (only shown when 2+ characters exist). Duplicate → creates copy with "(Copy)" suffix. Delete → confirmation dialog. Tap a CharacterCard → Character Detail. Tap a SceneCard or the Scenes "Studio" header action → opens Scene Studio. |
| **States** | |
| | *Draft* — Play disabled. Edit, Duplicate, Delete, "Cast Characters", "Generate Cast", and "Map Relationships" (2+ chars) action chips available. Cast section shows real characters. |
| | *Cast loading* — Spinner in the Cast section. Error state includes retry button. |
| | *Cast empty (draft)* — "No characters cast yet. Every story needs a cast." with "Cast Characters" and "Generate Cast" CTA buttons. **Scenes section disabled** — Studio action and scene cards are inactive with explanation: "Cast at least one character before writing scenes." |
| | *Generating* — "Your cast is performing..." with link to Scene Studio. Cast section still visible. |
| | *Ready* — Play, Export, Duplicate, Delete available. |
| | *Failed* — Warning banner. "Some scenes need review." Link to Scene Studio. |
| | *Generating cast* — "Generate Cast" chip shows spinner; Cast section shows skeleton cards during API call. |
| **Navigation** | ← My Stories. → Scene Studio, Export & Share. |

---

### 15. Cast Library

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

### 16. Character Detail

| Attribute | Detail |
|-----------|--------|
| **Purpose** | View full character profile — visual references, voice settings, personality, and usage across stories. |
| **Persona** | All |
| **Key Elements** | **Header**: Character name, avatar (full reference image), "Used in X stories" badge. **Reference Images**: Full-width gallery of 1-3 reference images. Tap to view full-screen. **Voice Profile**: Tone, accent, pitch, pace displayed as labeled values. "Preview Voice" button plays a sample line. **Personality**: Trait chips + free-text description. **Relationships link**: "View in Relationship Mapper" button → opens Relationship Mapper with this character pre-selected. **Stories Used In**: Horizontal scrollable story cards where this character appears. **Actions**: Edit (opens Character Creator pre-filled), Duplicate, Delete, Import to Story. |
| **Interactions** | View reference images full-screen. Preview voice. Tap story card → Story Detail. Edit → Character Creator. |
| **States** | |
| | *Full profile* — All sections populated. |
| | *No reference images* — "Add reference images to help your character stay consistent across stories." |
| | *No stories used in* — "This character hasn't been cast in any stories yet." |
| **Navigation** | ← Cast Library. → Character Creator (edit mode). → Relationship Mapper (with character pre-selected). → Story Detail (via story cards). |

---

### 17. Profile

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

### 18. Credit Management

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

### 19. Subscription Management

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

### 20. Settings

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

### 21. Platform Publish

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
| **Edge Cases** | Platform token expired → re-authenticate prompt. Rate-limited by platform → queued with estimate. |
| **Navigation** | ← Export & Share. |

---

## Phase 2 — Growth Screens

### 22. Model Selector

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Choose between Spotlight, Limelight, and Premiere models with capability descriptions and cost comparisons. |
| **Persona** | All (paid users for Limelight/Premiere) |
| **Key Elements** | **Model cards**: Three cards (Spotlight, Limelight, Premiere) with: model name, one-line strength description, capability tags (e.g., "Fast turnaround", "Expressive faces", "Cinematic quality"), estimated speed (e.g., "~30 sec per scene"), per-scene credit cost, sample output thumbnail. **Auto-recommend badge**: System suggests a model based on story characteristics. **Comparison toggle**: Side-by-side view of two models. **Select button**: Sets model for the story. |
| **Interactions** | Tap model card → select (radio behavior). Compare toggle → side-by-side cards. Free-tier: Limelight and Premiere locked with upgrade prompt. Creator: Premiere locked with upgrade prompt. |
| **States** | |
| | *All available* (Pro/Studio) — Three cards selectable. |
| | *Limited access* (Free) — Spotlight only; Limelight/Premiere show upgrade prompt. |
| | *Partial access* (Creator) — Spotlight + Limelight selectable; Premiere shows upgrade prompt. |
| | *Selected* — Card highlighted with Dramatic Crimson border. |
| **Navigation** | ← New Story Setup. Returns to Story Setup with model selection applied. |

---

### 23. Team Workspace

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

### 24. Comment & Review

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

### 25. Multi-Language Dubbing

| Attribute | Detail |
|-----------|--------|
| **Purpose** | Generate alternate language versions of a story with translated dialogue, preserved voice characteristics, and adapted lip-sync. |
| **Persona** | Educators, Indie Devs |
| **Key Elements** | **Original language badge**: Shows source language. **Language selector**: Multi-select dropdown or grid of 50+ languages. Search by language name. **Dub preview**: Per-language, per-scene preview — select language + scene to watch dubbed version. **Voice preservation toggle**: "Match original character voices in new language" (on by default). **Lip-sync quality indicator**: Per-language quality score. **CostPreview**: Credits per language (1 credit per scene per language). **Generate All button**: Starts dubbing for selected languages. **Export per language**: Download individual language tracks or multi-track video. |
| **Interactions** | Select languages. Preview dubbed segments. Regenerate per language if quality is poor. Export dubbed versions. |
| **States** | |
| | *No languages selected* — Selector prominent. |
| | *Dubbing in progress* — Progress per language. |
| | *Dubbing complete* — Per-language preview available. |
| | *Quality warning* — Some languages show low lip-sync score, with regenerate suggestion. |
| **Edge Cases** | Available on Studio plan only. Features like dubbing and lip-sync adaptation require Studio tier. |
| **Navigation** | ← Export & Share. |

---

### 26. Branching Dialogue Editor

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

### 27. API & Enterprise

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
| **CharacterPicker Sheet** | Character selection on Scene Studio | Grid of character avatars with checkmarks. Multi-select. "Done" applies selection. |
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
- Swipe gestures for navigation (back, scene changes).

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
| **Wizard (Step-by-Step)** | Onboarding only (5 steps for first-time users: Welcome → Template → Characters → Dialogue → Generate). Main story creation has no wizard — Story Detail is the hub. |
| **Push Navigation** | Detail screens (Story Detail, Character Detail) pushed onto nav stack. Back button returns. |
| **Modal Sheets** | Quick actions (character picker, credit top-up) and the Generate Scene modal with per-scene swipeable pages, fixed header action buttons (Merge All / Watch Full / Export), and cost preview. Dismissible by swipe or tap-outside. |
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
