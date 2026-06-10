# Dramatix Features

> **How to use this document**: Each feature has a unique ID used across all docs (roadmap slices, user flows, screens). Features are phased, prioritized, and dependency-mapped for parallel work planning. For the product concept, see [README](README.md).

---

## Feature Catalog

### F-001 — Auth & User Profile

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | None |
| **Blocks** | F-002, F-003, F-014, F-015, F-016 |

User authentication via Firebase Auth (Apple, Google, Email), user profile management (display name, avatar, preferences), session persistence, and sign-out. Backend validates JWT on all endpoints.

**Acceptance Criteria**:
- Sign in with Apple / Google / Email on iOS and Android
- JWT validated by API Gateway and FastAPI middleware
- User profile CRUD (display name, preferences)
- Session persists across app restarts
- Sign out clears session; re-auth required

**Screens**: Splash, Sign In / Sign Up, Profile

---

### F-002 — Story Project Management

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-001 |
| **Blocks** | F-003, F-004, F-005, F-017 |

Full CRUD for story projects: create with title/premise/genre/style/model/aspect ratio/language, retrieve with scene and character joins, update (blocked during generation), soft-delete with cascade, list with filters/pagination, duplicate (deep copy). Dashboard shows recent stories, quick-start templates, and credit balance.

**Acceptance Criteria**:
- Create story with all setup fields; saved as `draft`
- List stories with status filter (draft/planning/generating/completed/failed)
- Duplicate story copies scenes and characters
- Delete cascades to scenes and segments (soft delete)
- Dashboard shows recent stories, template grid, and cast library shortcut
- Empty state for new users with CTA

**Screens**: Dashboard, My Stories, Story Detail, New Story Setup

---

### F-003 — Character Creator (Cast Generation)

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-001, F-002 |
| **Blocks** | F-004, F-005, F-006 |

Define character profiles with visual attributes (appearance, style), voice attributes (tone, accent, pitch, pace), personality traits, and speech patterns. Upload or auto-generate up to 3 reference images per character. Optionally auto-generate characters via LLM from the story premise and genre — the system builds a prompt, requests a JSON array of characters with names, roles, visual/voice attributes, personality traits, and speech patterns, then creates Character rows in the database. Character relationships are handled separately in F-004. Per-story character limit: 4 (MVP). Characters can optionally be saved to user's library for reuse.

**Acceptance Criteria**:
- Create character with all attribute fields
- Upload reference image from gallery/camera
- Auto-generate reference image from visual description
- AI auto-generate characters from story premise/genre (LLM prompt → JSON array → DB rows)
- Set primary speaker/listener roles
- MVP enforces 1-4 character limit
- Delete character removes from story
- After cast is created, user is prompted to "Map Relationships" (navigates to F-004)

**API Endpoints**: `POST /api/v1/characters/auto-generate` — accepts `story_id` and `count` (1-4, default 2), returns 201 with generated character items
**Screens**: Character Creator, Character Detail

---

### F-004 — Character Relationship Mapper

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-003 |
| **Blocks** | F-005 |

Define directional relationships between characters in a story. Each relationship is a directed edge from one character to another with a free-text description of the dynamic (e.g., "mentors", "secretly admires", "rivals", "father and son"). Relationships are story-scoped — the same two characters can have different dynamics in different stories. Stored as CharacterRelationship rows with `UNIQUE(story_id, from_character_id, to_character_id)`.

The Relationship Mapper screen displays characters as nodes in a directed graph. Users add edges by selecting a source character, a target character, and entering a description. AI can also auto-generate relationships from the story premise and character profiles.

**Acceptance Criteria**:
- Add a relationship: select source character → select target character → enter description text
- Delete a relationship
- View relationship map as a directed graph (nodes = characters, edges = descriptions)
- AI auto-generate all relationships from story premise + character profiles (single tap)
- Relationships appear in continuity context for generation
- Unique constraint prevents duplicate (story, from, to) entries

**API Endpoints**:
- `GET /api/v1/stories/{story_id}/relationships` — list all relationships for a story
- `POST /api/v1/stories/{story_id}/relationships` — create a relationship
- `DELETE /api/v1/stories/{story_id}/relationships/{relationship_id}` — delete a relationship
- `POST /api/v1/stories/{story_id}/relationships/auto-generate` — AI generate all relationships from premise + character profiles
**Screens**: Relationship Mapper

---

### F-005 — Scene Studio (Builder + Scene Management)

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-002, F-003, F-004 |
| **Blocks** | F-006, F-010 |

The **Scene Studio** is the consolidated workspace for per-scene dialogue writing and full scene management. The main canvas shows only the active scene's dialogue editor, maximizing writing space. All scene management lives in an **end drawer**: draggable scene list with reorder, add/edit (bottom modal form), auto-plan, split/merge/delete. Swipe left/right to navigate between scenes. Character quick-select and scene details in the end drawer. Characters can be accessed from the end drawer by tapping a character. **Constraint**: Cannot enter Scene Studio if the story has 0 characters — user must create at least one character first. The Generate Scene button opens a bottom modal with cost breakdown and Merge All / Watch Full / Export action buttons. Relationship context from F-004 feeds into the continuity engine for richer character dynamics during generation.

**Acceptance Criteria**:
- **Dialogue**: Assign speaker, emotion tag, pause duration per line. Add/delete/reorder lines via drag handles. Live duration estimate in bottom bar. Save with unsaved-changes protection.
- **Scene management** (end drawer): Manual scene creation and editing via bottom modal form (title, location, time, mood, characters as FilterChips, transitions, direction notes). Auto-plan generates scenes from story premise. Drag-and-drop scene reorder. Split and merge scenes. Delete with confirmation. Free tier: max 5 scenes.
- **Navigation**: Swipe left/right to switch scenes. Tap scene card in Story Detail → opens Scene Studio with that scene selected (`?sceneId=` deep-link). Tap character in end drawer → opens Character Creator. Back navigation returns to Story Detail. **Cannot access Scene Studio if story has 0 characters.**
- **Generate modal**: Fixed header with scene badge, swipe chevrons, and three action buttons: **Merge All** (concatenates all generated scenes into the full story video and bakes in subtitles), **Watch Full** (opens video player to preview the merged video), **Export** (download or share the finished video). Swipeable PageView body for per-scene cost breakdown (Stage 1 / Stage 2 / continuity / total), Start Generation button, and progress placeholder.
- **States**: Loading, empty, error, populated. End drawer open/closed. Scene form modal. Generate modal. Unsaved changes prompt.

**Screens**: Scene Studio (end drawer + form modal + generate modal; accessed from Story Detail)

---

### F-006 — Structured Prompt Engine

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-003, F-005 |
| **Blocks** | F-007, F-008 |

Assembles Stage 1 (scene image) and Stage 2 (video) prompts from scene data, character profiles, continuity context, and model-specific tokens. Manages reference image selection within model limits (max 3: scene image + 2 priority characters). All prompt engineering is internal — users interact only with character profiles, scene descriptions, and dialogue; the system handles prompt assembly behind the scenes. Supports retry refinement based on quality validator feedback.

**Acceptance Criteria**:
- Build Stage 1 prompt: scene setting + all character visual descriptions + mood
- Build Stage 2 prompt: scene image ref + 2 character refs + full dialogue + voice attributes + emotional context
- Reference selection adapts per scene (0/1/2/3+ characters)
- Prompt assembly is fully automated — no user-facing prompt controls needed
- Retry refinement adjusts prompt params based on failure reason

**Screens**: None — entirely internal; no user-visible prompt UI

---

### F-007 — Scene Image Generation (Stage 1)

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-006 |
| **Blocks** | F-008, F-010 |

Integrate one image model via adapter to generate scene frames capturing all characters in setting. Generates a single scene image per segment that serves as the primary visual anchor for Stage 2. Multiple image model options available (including Gemini for high-quality stills). Generation target: 2-5 seconds. Supports up to 3 retries per segment. Saves result to R2/MinIO with thumbnail. Tracks generation job metadata (model, provider, prompt, timing, cost).

**Acceptance Criteria**:
- Generate scene image from Stage 1 prompt
- Image shows all characters present in scene setting
- Saves full-res + thumbnail to R2
- Tracks generation metadata (model, provider, prompt, timing)
- 2-5 second target; Stage 1 thumbnail appears in UI on completion
- Retry up to 3 times on failure (automatic; no extra user cost)

**Screens**: Scene Studio (Stage 1 status)

---

### F-008 — Video Generation (Stage 2)

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-006, F-007 |
| **Blocks** | F-011, F-013 |

Integrate one video model via adapter to generate animated video segments with synchronized dialogue audio, lip-sync, and character performance. Receives scene image + up to 2 character refs + dialogue script + continuity context. Generation target: 15-45 seconds per ~30s segment. Supports up to 3 retries. Tracks quality score from validator.

**Acceptance Criteria**:
- Generate video from Stage 2 prompt (scene image + char refs + dialogue + context)
- Synchronized dialogue audio with reasonable lip-sync
- Multi-character rendering with proper spatial placement
- 15-45 second target per 30s segment
- Retry up to 3 times on failure (automatic; no extra user cost)
- Tracks quality score from QualityValidator

**Screens**: Scene Studio (Stage 2 status, WebSocket-driven)

---

### F-009 — Continuity Engine

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-007, F-008 |
| **Blocks** | F-010 |

Maintains story continuity across segments — tracks last scene image URL, emotional state, last speaker, last action, character states, and rolling plot summary. Cached in Redis during active generation; persisted in PostgreSQL. Provides continuity context to each generation call. Supports state summarization for long stories (20+ scenes) and edit propagation (when user edits an earlier segment, downstream segments are flagged).

**Acceptance Criteria**:
- Initialize continuity state on story creation
- Update after each completed segment (save last image, emotional state, last action)
- Provide structured context payload to PromptBuilder per segment
- Summarize state for stories with 20+ segments to prevent context bloat
- Propagate edits: editing segment N flags segments N+1 onward as stale

**Screens**: Implemented behind the scenes; effects visible in Scene Studio (stale badges)

---

### F-010 — Generation Orchestrator & Progress

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-005, F-006, F-007, F-008, F-009 |
| **Blocks** | F-011 |

Central orchestrator that coordinates the two-stage pipeline **per scene**: scene sequencing → Stage 1 → Stage 2 → quality validation → continuity update. Generation is launched one scene at a time from the Scene Studio. Enqueues segments to SQS, processes via worker Lambda, streams progress to Flutter client via WebSocket. Manages segment lifecycle state machine and credit consumption tracking. Handles scene insertion: new scenes are enqueued independently; downstream scenes flagged stale after insertion.

**Acceptance Criteria**:
- Generate scene: enqueue one scene's segments, process sequentially with continuity from previous scene
- WebSocket events: `generation:status`, `scene:preview`, `scene:complete`, `generation:error`, `credit:update`
- Cancel generation: stops queue for current scene, preserves completed stages
- Credit consumption tracked per scene
- Segment lifecycle: pending → stage1_running → stage1_completed → stage2_running → completed/failed
- Scene insertion: new scene enqueued independently; downstream scenes receive stale flag

**Screens**: Scene Studio (generation progress integrated into per-scene builder)

---

### F-011 — Video Preview Player

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P0 |
| **Depends on** | F-008, F-010 |
| **Blocks** | F-013 |

Inline video player triggered from the **Watch Full** button in the Scene Studio's generate modal. Previews the merged story video (or individual scene videos) in a full-screen overlay. No approval step — the user watches and decides for themselves if the result is solid. Playback controls: play/pause, scrub bar, 10s skip, full-screen. Scene metadata shown: scene name, duration, model used, credit cost. If changes are needed, the user closes the player, edits the scene naturally in the main canvas, regenerates, and previews again.

**Acceptance Criteria**:
- Watch Full button in generate modal opens video player overlay
- Play merged video with full playback controls
- Play individual scene videos via scene selector
- Full-screen playback mode
- Scene info bar (scene, duration, model, cost)
- No approval step — user decides when done via Export button

**Screens**: Scene Studio (video player overlay triggered from generate modal)

---

### F-012 — Scene Editing & Regeneration

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-008 |
| **Blocks** | None |

Natural editing workflow within Scene Studio — no extra steps, modes, or options sheets. Users edit dialogue, characters, or scene settings directly on the main canvas or in the end drawer. After making changes, they tap **Generate Scene** to regenerate the affected scene through the full two-stage pipeline. The system handles regenerating scene image and video. Scene reordering triggers continuity update and flags downstream scenes as stale. Scene insertion between generated scenes: new scene enqueued independently, downstream scenes flagged stale — user regenerates or keeps. Users can merge all scenes and export the video; if they want further changes after previewing, they simply edit and regenerate again — no limit.

**Acceptance Criteria**:
- Edit dialogue, characters, or scene settings directly in Scene Studio
- Tap Generate Scene to regenerate — no stage selection; system handles full regeneration
- Reorder scenes and flag downstream scenes as stale
- Insert scene between generated scenes; downstream flagged stale
- Character attribute changes update continuity context
- Credit cost shown in generate modal before regeneration

**Screens**: Scene Studio (edits on main canvas + end drawer; regeneration via generate modal)

---

### F-013 — Story Export

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-008, F-011 |
| **Blocks** | None |

Export triggered from the **Export** button in the Scene Studio generate modal — located next to Watch Full. By the time Export is tapped, the video has already been merged and subtitled via **Merge All** — the final video is already rendered at the story's chosen aspect ratio and resolution. Export simply: downloads the finished video to the device, shares via native share sheet, or publishes directly to connected social platforms (TikTok, Instagram, YouTube). No transcoding, aspect ratio changes, or resolution options at export time — all were locked in during story setup and Merge All.

**Acceptance Criteria**:
- Download merged video to device storage
- Share via native OS share sheet
- Direct publishing to connected TikTok, Instagram, YouTube accounts (OAuth)
- Audio-only MP3 extract of the merged video
- Individual scene downloads

**Screens**: Export & Share (download/share/publish buttons only)

---

### F-014 — Onboarding & Templates

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-001, F-002 |
| **Blocks** | None |

Guided first-time user experience: 5-step wizard creating a simple 2-character, 1-scene story in under 2 minutes. Template gallery with pre-built stories organized by genre, cast size, and tone. One-tap template start pre-fills story setup. Skip-wizard option for experienced users.

**Acceptance Criteria**:
- 5-step onboarding wizard: Welcome → Template → Characters → Dialogue → Generate (launches Scene Studio with pre-filled scene)
- Pre-filled defaults from template; user can edit any field
- Skip wizard link available on every step
- Template gallery: browse by genre, preview template details, start with one tap
- Template detail shows cast, scenes, and estimated credits

**Screens**: Onboarding Wizard, Template Gallery

---

### F-015 — Credit System (Basic)

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-001 |
| **Blocks** | F-104 |

Credit balance tracking: 3 free credits for new users, credit consumption on generation (1 credit/scene Spotlight), balance display in header and dashboard. Low/zero balance states with top-up prompts. Credit packs available for purchase via Stripe (mobile) / IAP (app stores).

**Acceptance Criteria**:
- 3 free credits granted on sign-up
- Credit deducted per scene generation (1 credit = 1 Spotlight scene ≤60s)
- CreditBadge component visible in header and dashboard
- Low balance (<10) shows amber warning; zero balance blocks generation actions
- Credit pack purchase flow (Sample: $9/10 credits, Creator: $22/30 credits)

**Screens**: Credit Management (basic), CreditBadge (shared component)

---

### F-016 — Content Moderation (Basic)

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-001 |
| **Blocks** | None |

Input text filtering for story premises, character descriptions, and dialogue scripts. Regex and ML classifier detects hate speech, harassment, and explicit violence. Output content scan on generated video/images. Blocked content is rejected with explanation; ambiguous content enters human review queue.

**Acceptance Criteria**:
- Input text filter on story/character/dialogue submissions
- Block hate speech, harassment, and explicit violence
- Generated content scan on video output
- Blocked: reject with explanation
- Flagged: queue for human review

**Screens**: Error states and moderation notices (no dedicated screen in MVP)

---

### F-017 — Story Cover Image

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-002, F-007 |
| **Blocks** | None |

Set a cover image for a story to visually distinguish it in the dashboard, library, and share previews. Options: upload from device gallery/camera, or auto-generate from the story premise, genre, and character descriptions. Auto-generation uses the Stage 1 image model to produce a cinematic cover still.

If no cover is set during story setup, the **first generated scene image** automatically serves as the cover once Scene 1 completes generation. Before that point, a genre-based placeholder is shown.

**Acceptance Criteria**:
- Upload cover image from device gallery or camera during New Story Setup
- Auto-generate cover image from story premise + genre + character descriptions (0.5 credits)
- Cover image appears on story cards (Dashboard, My Stories), Story Detail header, and export/share previews
- Cover can be changed later from Story Detail (upload new or regenerate)
- Auto-generation shows loading state with skeleton placeholder
- If no cover set: genre-based placeholder shown until first scene image is generated, then scene image becomes cover
- Cover image stored in R2/MinIO; URL persisted on story record

**Screens**: New Story Setup (cover image field), Story Detail (cover image editing)

---

### F-018 — AI Batch Story Generation

| Field | Value |
|-------|-------|
| **Phase** | 1 — MVP |
| **Priority** | P1 |
| **Depends on** | F-003, F-004, F-005 |
| **Blocks** | None |

Offers an alternative story creation path alongside the guided wizard. Instead of step-by-step setup (premise → cast → relationships → scenes), the user types a free-form story description (everything they know about the story), and the AI parses it into structured data in one batch: story details, characters, relationships, scenes, and dialogue. Media generation (character reference images, scene images, videos) is excluded — the user reviews the AI-generated structure and then manually triggers media generation per scene.

The AI parses the free-form input via an LLM prompt that extracts: story title/premise/genre, character profiles, character relationships, scene breakdowns, and dialogue scripts — all mapped to the existing data model (Story, Character, CharacterRelationship, Scene rows). After generation, the user lands on a review screen showing the full story structure, can edit any element using existing screens (Character Creator, Relationship Mapper, Scene Studio), and then proceeds to manual media generation per scene.

**Acceptance Criteria**:
- "AI Generate Story" option presented alongside "Guided Wizard" on story creation
- Free-form text input (multi-line, no minimum length)
- AI parses input into: Story + Characters + CharacterRelationships + Scenes + Dialogue
- Post-generation review screen shows all parsed elements
- User can edit any element before media generation
- Media generation remains manual per-scene (same as guided path)
- Graceful handling of incomplete/ambiguous input (AI fills gaps with sensible defaults)

**API Endpoints**:
- `POST /api/v1/stories/ai-generate` — accepts free-form text, returns generated story structure (Story + Characters + Relationships + Scenes + Dialogue). Does NOT generate media.
**Screens**: Story Creation Choice, AI Story Input, AI-Generated Story Review

---

## Phase 2 — Growth Features

### F-101 — Model Abstraction Layer

| Field | Value |
|-------|-------|
| **Phase** | 2 — Growth |
| **Priority** | P0 |
| **Depends on** | F-007, F-008 |
| **Blocks** | F-103 |

Adapter pattern supporting multiple AI providers behind user-friendly labels (Spotlight/Limelight/Premiere). Each provider declares its capabilities (image generation, video generation, text generation, or any combination) via `get_capabilities()`. Providers include Kling (image + video), Veo (video), Sora (video), and Gemini (image + text). Image/video model routing is based on user's tier selection per story. Text generation (LLM-assisted scene auto-segmentation, character suggestions) is transparently routed to the cheapest capable provider. Fallback routing on provider failure. Users select image/video model tier per story with capability descriptions and cost comparison.

**Acceptance Criteria**:
- 3 model tiers: Spotlight (balanced), Limelight (expressive faces), Premiere (cinematic)
- Adapter pattern isolates provider-specific logic
- Auto-routing recommends model based on scene characteristics
- Text generation (auto-segmentation, character suggestions) routed transparently via adapter layer; user does not select a text model tier
- Fallback to alternate provider on primary failure
- Model selector UI with capability tags and cost comparison

**Screens**: Model Selector

---

### F-102 — Cast Library

| Field | Value |
|-------|-------|
| **Phase** | 2 — Growth |
| **Priority** | P0 |
| **Depends on** | F-003 |
| **Blocks** | F-105 |

Save characters as reusable "cast members" across unlimited stories. Browse, search, and import characters from library. Auto-casting suggests compatible characters from user's library based on story premise. Cast sharing between collaborators (Phase 2). Limits: Free tier (5), Credit Packs (20), Creator (50), Pro/Studio (unlimited).

**Acceptance Criteria**:
- Save character to cast library (toggle)
- Browse/search cast library by name, trait, voice type
- Import character into new or existing story
- Auto-casting suggests characters from library based on premise
- Character detail shows story usage count
- Free tier limit: 5; Credit Packs: 20; Creator: 50; Pro/Studio: unlimited

**Screens**: Cast Library, Character Detail

---

### F-103 — Quality Validator

| Field | Value |
|-------|-------|
| **Phase** | 2 — Growth |
| **Priority** | P1 |
| **Depends on** | F-101 |
| **Blocks** | None |

Automated quality scoring (0.0-1.0) for generated outputs. Checks: character presence (≤1 missing → retry Stage 1; >1 missing → user review), dialogue detection (<80% lines → retry Stage 2), lip-sync quality, minimum resolution. Stage-isolated retry logic with budget management. User-facing quality indicator per segment.

**Acceptance Criteria**:
- Quality score 0.0-1.0 per segment
- Character presence check comparing output to expected character list
- Dialogue detection threshold: ≥80% lines detected
- Stage-isolated retry: only retry the failing stage
- Quality indicator badge on scene in Scene Studio

**Screens**: Scene Studio (quality badge, implemented behind the scenes)

---

### F-104 — Monetization System (Full)

| Field | Value |
|-------|-------|
| **Phase** | 2 — Growth |
| **Priority** | P0 |
| **Depends on** | F-015 |
| **Blocks** | None |

Full credit-based monetization: credit packs (Sample/Creator/Pro/Studio), subscription plans (Creator $19/mo, Pro $49/mo, Studio $129/mo), credit rollover/expiry, payment processing via Stripe + IAP, subscription lifecycle (upgrade/downgrade/cancel/dunning), transaction history, usage analytics. See [Monetization](monetization.md) for full pricing.

**Acceptance Criteria**:
- Credit pack purchase and subscription sign-up flows
- Payment processing: Stripe (web) + Apple/Google IAP (mobile)
- Plan upgrade mid-cycle: prorated credit top-up
- Plan downgrade: takes effect next billing cycle
- Payment failure dunning: retry at 3, 7 days; pause at 30 days
- Transaction history with date, amount, description, balance
- Free tier watermark on exports

**Screens**: Credit Management (full), Subscription Management

---

### F-105 — Team Collaboration

| Field | Value |
|-------|-------|
| **Phase** | 2 — Growth |
| **Priority** | P1 |
| **Depends on** | F-001, F-102 |
| **Blocks** | None |

Team workspaces with role-based access (Owner/Editor/Viewer). Invite collaborators via email. Shared stories and cast libraries. Per-member role management. Activity feed showing recent actions. Comment and review on specific scenes and dialogue lines with timestamped feedback.

**Acceptance Criteria**:
- Invite team members via email with role assignment
- Editor: can edit scenes, dialogue, characters, launch generation
- Viewer: can view scenes, preview videos, leave comments
- Shared cast library visible to all team members
- Activity feed: who edited what, comments added, segments generated
- Timestamped comments on specific scenes/lines with resolve workflow
- Pro plan: 3 seats; Studio: 10 seats

**Screens**: Team Workspace, Comment & Review

---

### F-106 — Subtitles & Captions

| Field | Value |
|-------|-------|
| **Phase** | 2 — Growth |
| **Priority** | P1 |
| **Depends on** | F-008, F-013 |
| **Blocks** | None |

Auto-generate subtitles from dialogue script. Burn-in rendering during Merge All. SRT file download for external use. Editable subtitle text and timing before Merge All. Credit cost: 0.5 credits per story for burn-in.

**Acceptance Criteria**:
- Auto-generate subtitles from dialogue script text and timing
- Burn-in subtitles on video during Merge All
- SRT file download option
- Edit subtitle text and timing before Merge All
- Included in Pro/Studio subscriptions; 0.5 credits per story otherwise

**Screens**: Merge All flow (subtitle preferences + editor)

---

## Phase 3 — Advanced Features

### F-201 — Multi-Language Dubbing

| Field | Value |
|-------|-------|
| **Phase** | 3 — Advanced |
| **Priority** | P1 |
| **Depends on** | F-008, F-101 |
| **Blocks** | None |

Generate alternate language versions of a story with translated dialogue, preserved voice characteristics, and adapted lip-sync. Support 50+ languages. Per-language preview before export. Credit cost: 1 credit per scene per language. Available on Studio plan only.

**Acceptance Criteria**:
- Select target language(s) from 50+ supported
- Generate dubbed audio with voice characteristic preservation
- Lip-sync adaptation per language
- Preview dubbed segments per language before export
- Export individual language tracks or multi-track video
- Studio plan only (available on Studio and Enterprise tiers)

**Screens**: Multi-Language Dubbing

---

### F-202 — Branching Dialogue

| Field | Value |
|-------|-------|
| **Phase** | 3 — Advanced |
| **Priority** | P2 |
| **Depends on** | F-005, F-008 |
| **Blocks** | None |

Define dialogue choice points where character responses create alternate story branches. Visual tree editor for non-linear narratives. Generate all branches independently. Viewer-facing interactive mode for choose-your-own-adventure exports.

**Acceptance Criteria**:
- Define choice points in dialogue: "Character says X → Branch A; Character says Y → Branch B"
- Visual branch tree showing main story line with branches at choice points
- Generate all branches independently with credit cost per branch
- Export as interactive video with clickable choices
- Export individual branch as standalone video

**Screens**: Branching Dialogue Editor

---

### F-203 — API Access & Enterprise

| Field | Value |
|-------|-------|
| **Phase** | 3 — Advanced |
| **Priority** | P2 |
| **Depends on** | F-010, F-104 |
| **Blocks** | None |

REST API for developers with API key management, rate limiting, and webhook callbacks on generation completion. SDK wrappers (JS, Python). Enterprise features: SSO (SAML/OIDC), white-label export (custom watermark, branded footer), dedicated support SLA, volume licensing, usage analytics dashboard.

**Acceptance Criteria**:
- REST API with API key creation/revocation and permission scopes
- Webhook callbacks: generation completion, segment status change
- Rate limiting per API key with usage dashboard
- SSO: SAML/OIDC metadata upload, domain verification, enforced SSO toggle
- White-label: custom watermark, branded export footer, custom color override
- Dedicated support SLA for enterprise contracts

**Screens**: API & Enterprise

---

### F-204 — Web App & Template Marketplace

| Field | Value |
|-------|-------|
| **Phase** | 3 — Advanced |
| **Priority** | P2 |
| **Depends on** | F-002, F-014 |
| **Blocks** | None |

Responsive Flutter web application for desktop/tablet access with feature parity to mobile. Keyboard shortcuts for power users. Deep linking for shared stories. User-submitted template marketplace with browse by genre/cast/duration, one-click remix, and creator revenue share.

**Acceptance Criteria**:
- Full responsive web build from Flutter codebase
- Desktop-optimized layouts: multi-column dashboard, two-pane dialogue editor, sidebar segment selector
- Keyboard shortcuts (Ctrl+Enter to generate, etc.)
- Deep linking: `dramatix.com/story/[id]`
- Template marketplace: submit, browse, remix templates
- Creator revenue share on template usage

**Screens**: Web App (all screens responsive), Template Marketplace

---

## Feature Dependency Graph

```mermaid
graph TD
    subgraph "Phase 1 — MVP"
        F001["F-001 Auth"] --> F002["F-002 Story Mgmt"]
        F001 --> F003["F-003 Character Creator"]
        F002 --> F003
        F003 --> F004["F-004 Relationship Mapper"]
        F004 --> F005["F-005 Scene Studio"]
        F002 --> F005
        F003 --> F006["F-006 Prompt Engine"]
        F005 --> F006
        F006 --> F007["F-007 Stage 1: Image"]
        F006 --> F008["F-008 Stage 2: Video"]
        F007 --> F008
        F007 --> F009["F-009 Continuity"]
        F008 --> F009
        F005 --> F010["F-010 Orchestrator"]
        F006 --> F010
        F007 --> F010
        F008 --> F010
        F009 --> F010
        F008 --> F011["F-011 Preview"]
        F008 --> F012["F-012 Editing"]
        F008 --> F013["F-013 Export"]
        F011 --> F013
        F001 --> F014["F-014 Onboarding"]
        F002 --> F014
        F001 --> F015["F-015 Credits"]
        F001 --> F016["F-016 Moderation"]
        F002 --> F017["F-017 Cover Image"]
        F007 --> F017
        F003 --> F018["F-018 AI Batch Gen"]
        F004 --> F018
        F005 --> F018
    end

    subgraph "Phase 2 — Growth"
        F007 --> F101["F-101 Model Abstraction"]
        F008 --> F101
        F101 --> F103["F-103 Quality Validator"]
        F003 --> F102["F-102 Cast Library"]
        F015 --> F104["F-104 Monetization"]
        F001 --> F105["F-105 Collaboration"]
        F102 --> F105
        F008 --> F106["F-106 Subtitles"]
        F013 --> F106
    end

    subgraph "Phase 3 — Advanced"
        F008 --> F201["F-201 Dubbing"]
        F101 --> F201
        F005 --> F202["F-202 Branching"]
        F008 --> F202
        F010 --> F203["F-203 API/Enterprise"]
        F104 --> F203
        F002 --> F204["F-204 Web/Marketplace"]
        F014 --> F204
    end
```

---

## Features by Phase

| Phase | Features | Count |
|-------|----------|-------|
| **1 — MVP** | F-001 through F-018 | 18 |
| **2 — Growth** | F-101 through F-106 | 6 |
| **3 — Advanced** | F-201 through F-204 | 4 |
| **Total** | | **28** |

---

## Related Documents

- [Roadmap](roadmap.md): Development slices referencing these feature IDs
- [User Flow](user_flow.md): User journeys mapped to features
- [Screens](screens.md): UI implementation of features
- [Schema](schema.md): Data model supporting features
- [Architecture](architecture.md): Technical implementation of features
