# Dramatix Roadmap

## Overview

This roadmap organizes Dramatix development into **slices** — self-contained work units (1-3 weeks) that can be picked up and executed by cross-functional teams. Each slice references feature IDs from [Features](features.md), breaks work across development layers, and declares dependencies. The roadmap delivers video output from Phase 1, day one — no still-image-only phase.

> **Dates are aspirational targets** assuming development begins mid-2026. Actual milestones depend on team size, model API availability, and beta feedback. Sequencing and dependencies between slices are more important than calendar dates.

---

## Timeline Summary

```mermaid
gantt
    title Dramatix Development Phases
    dateFormat  YYYY-MM-DD
    axisFormat  %b %Y

    section Phase 1 - MVP
    S-1.1  Foundation & Dev Env        :s1a, 2026-06-15, 2w
    S-1.2  Auth & User Profile         :s1b, after s1a, 2w
    S-1.3  Story Management            :s1c, after s1b, 2w
    S-1.4  Character Creator           :s1d, after s1c, 3w
    S-1.4b Relationship Mapper        :s1db, after s1d, 1w
    S-1.5  Scene Studio                 :s1e, after s1db, 2w
    S-1.6  Dialogue Editor             :s1f, after s1e, 3w
    S-1.7  Prompt Engine               :s1g, after s1d, 3w
    S-1.8  Stage 1: Scene Image        :s1h, after s1g, 3w
    S-1.9  Stage 2: Video Gen          :s1i, after s1h, 3w
    S-1.10 Continuity Engine           :s1j, after s1h, 2w
    S-1.11 Generation Orchestrator     :s1k, after s1i, 3w
    S-1.12 Video Preview Player         :s1l, after s1k, 2w
    S-1.13 Editing & Export            :s1m, after s1l, 3w
    S-1.14 Onboarding & Templates      :s1n, after s1m, 2w
    S-1.15 Credits & Moderation        :s1o, after s1n, 2w
    S-1.17 AI Batch Story Gen          :s1q, after s1o, 2w
    S-1.16 Beta, Polish & Launch       :s1p, after s1q, 4w

    section Phase 2 - Growth
    S-2.1  Model Abstraction           :s2a, 2027-02-01, 4w
    S-2.2  Cast Library                :s2b, after s2a, 3w
    S-2.3  Monetization Full           :s2c, after s2b, 3w
    S-2.4  Quality Validator           :s2d, after s2a, 2w
    S-2.5  Collaboration               :s2e, after s2b, 4w
    S-2.6  Subtitles + Polish          :s2f, after s2c, 2w

    section Phase 3 - Advanced
    S-3.1  Multi-Language Dubbing      :s3a, 2027-08-01, 5w
    S-3.2  Branching Dialogue          :s3b, after s3a, 5w
    S-3.3  API & Enterprise            :s3c, after s3b, 4w
    S-3.4  Web App & Marketplace       :s3d, 2028-01-01, 6w
```

---

## Phase 1 — MVP: Core Dialogue Video Generation

**Goal**: Launch a functional platform generating multi-character dialogue video stories via the two-stage pipeline.

**Features**: F-001 through F-018 (18 features)  
**Target**: Beta Q4 2026, Public Launch Q1 2027

---

### Slice 1.1 — Foundation & Dev Environment

| Field | Value |
|-------|-------|
| **Features** | F-001 (partial) |
| **Timeline** | Weeks 1–2 |
| **Est. effort** | ~15 person-days |
| **Depends on** | None |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | FastAPI project scaffold, Docker Compose (API + PostgreSQL + Redis + MinIO + worker), Alembic migrations, CI/CD pipeline (GitHub Actions: lint, test, deploy) | 5d |
| **Frontend** | Flutter project scaffold, routing (`go_router`), design system tokens (colors, typography, spacing), shared component stubs | 3d |
| **Infra** | Terraform AWS base (VPC, subnets, security groups, RDS, ElastiCache, S3 backend + DynamoDB lock for state), dev/staging environments | 4d |
| **Design** | Color palette, typography scale, component library skeleton, screen mockups for auth flow | 2d |
| **AI/ML** | — | — |

**Deliverables**: Full local dev stack (`docker compose up` working), CI passing on PRs, Terraform plan running, deployable to `dev` environment.

---

### Slice 1.2 — Auth & User Profile

| Field | Value |
|-------|-------|
| **Features** | F-001 |
| **Timeline** | Weeks 2–3 |
| **Est. effort** | ~12 person-days |
| **Depends on** | S-1.1 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Firebase Admin SDK integration, JWT validation middleware, User API (GET/PATCH profile, DELETE account), auth dependency injection | 3d |
| **Frontend** | Splash screen (animated logo + session check), Sign In / Sign Up screens (Apple/Google/Email via Firebase Auth), Profile screen (read/edit display name, connected accounts) | 5d |
| **Infra** | API Gateway JWT authorizer, Firebase project setup, secrets in AWS Secrets Manager | 1d |
| **Design** | Auth screen designs (3 provider buttons, email form, error states), splash animation spec | 2d |
| **AI/ML** | — | — |

**Deliverables**: Full auth flow working end-to-end (sign in → JWT → API call → profile data returned).

---

### Slice 1.3 — Story Management & Dashboard

| Field | Value |
|-------|-------|
| **Features** | F-002 |
| **Timeline** | Weeks 3–5 |
| **Est. effort** | ~15 person-days |
| **Depends on** | S-1.2 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | StoryService (CRUD, list with filters, duplicate), Story API endpoints (`/api/v1/stories`), Template API (static and dynamic templates), Dashboard aggregation endpoint | 5d |
| **Frontend** | Dashboard screen (recent stories row, template grid, credit badge, cast shortcut, empty state), My Stories screen (grid/list toggle, filters, search), Story Detail screen (metadata, cast, scenes, actions), New Story Setup screen (title, premise, genre, style, model, aspect ratio, language) | 7d |
| **Infra** | PostgreSQL story/template tables, Alembic migration | 1d |
| **Design** | Dashboard layout (mobile portrait), story card component, template card component, empty state illustrations | 2d |
| **AI/ML** | — | — |

**Deliverables**: Users can create, list, view, and delete story projects. Dashboard shows relevant content per user state.

---

### Slice 1.3b — Story Cover Image

| Field | Value |
|-------|-------|
| **Features** | F-017 |
| **Timeline** | Week 5 (bundled with S-1.3 or standalone 2d) |
| **Est. effort** | ~5 person-days |
| **Depends on** | S-1.3 (F-002); auto-generate depends on S-1.8 (F-007) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Add `cover_image_url` column to Story table via Alembic migration, update StoryService to handle cover image upload to R2/MinIO and auto-generation via image model adapter | 2d |
| **Frontend** | Cover image field in New Story Setup (upload from gallery/camera, "Generate Cover" button), cover image display in Story Detail (hero image + change/regenerate actions), cover thumbnails on Dashboard and My Stories story cards | 2d |
| **Infra** | — (uses existing R2/MinIO bucket) | — |
| **Design** | Cover image placeholder state, upload progress, generate loading skeleton, genre-based fallback placeholder illustrations | 1d |
| **AI/ML** | Cover image generation prompt template (simpler than Stage 1: premise + genre + character summary → cinematic cover still). Uses same image model adapter as Stage 1. | — |

**Deliverables**: Users can set a cover image during story creation (upload or auto-generate). If no cover is set, the first generated scene image serves as the fallback.

---

### Slice 1.4 — Character Creator (Cast Generation)

| Field | Value |
|-------|-------|
| **Features** | F-003 |
| **Timeline** | Weeks 5–7 |
| **Est. effort** | ~16 person-days |
| **Depends on** | S-1.3 |
| **Blocks** | S-1.4b |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | CharacterService (CRUD, reference image upload to R2/MinIO, auto-generate ref image via image model, AI character generation via `generate_characters()` — LLM prompt from premise/genre → JSON array → Character rows), Character API endpoints (`/api/v1/characters`, `POST /api/v1/characters/auto-generate`), reference image validation (max 3, supported formats) | 5d |
| **Frontend** | Character Creator screen (horizontal character avatar row, form: name, visual attr, voice attr, personality chips, ref image upload/generate, "Generate Characters" button, "Map Relationships" next-step prompt when 2+ characters exist), CharacterPicker bottom sheet, auto-generate ref image loading state. Story Detail Cast section (fetches real characters via API, CharacterCard list, loading/error/empty states, "Cast Characters" and "Generate Cast" action chips). No relationship fields on this screen — relationships handled in S-1.4b. | 6d |
| **Infra** | R2 bucket setup, MinIO local config, IAM roles for Lambda → R2 access | 2d |
| **Design** | Character form layout, reference image grid (3 slots), voice attribute controls (tone selector, accent dropdown, pitch/pace sliders), personality chip row, "Generate Characters" button (OutlinedButton, StageGold, auto_awesome icon) | 2d |
| **AI/ML** | Reference image generation prompt template, image model adapter (single provider for MVP; Gemini evaluated as candidate). LLM prompt for AI character generation: premise + genre → structured JSON response with name, role, visual_description, voice_description, personality_traits. Uses text generation adapter (GeminiAdapter). | 1d |

**Deliverables**: Users can create 1-4 characters per story with full visual/voice/personality profiles and reference images. Users can auto-generate a cast from the story premise. Relationship mapping is a separate step (S-1.4b).

---

### Slice 1.4b — Relationship Mapper

| Field | Value |
|-------|-------|
| **Features** | F-004 |
| **Timeline** | Week 7 (bundled with S-1.4 or standalone 2d) |
| **Est. effort** | ~8 person-days |
| **Depends on** | S-1.4 |
| **Blocks** | S-1.5 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Relationship API endpoints (`GET /api/v1/stories/{story_id}/relationships`, `POST /api/v1/stories/{story_id}/relationships`, `DELETE /api/v1/stories/{story_id}/relationships/{id}`, `POST /api/v1/stories/{story_id}/relationships/auto-generate`), CharacterRelationshipService (CRUD, AI auto-generate via LLM prompt from premise + character profiles → relationship edges), unique constraint enforcement (`UNIQUE(story_id, from_character_id, to_character_id)`) | 3d |
| **Frontend** | Relationship Mapper screen (directed graph of character nodes + edges, add relationship bottom sheet: source/target selectors + description field, relationship list with swipe-to-delete, "Generate Relationships" button), Story Detail "Map Relationships" action chip (enabled when 2+ characters), Character Creator "Map Relationships" next-step prompt | 3d |
| **Infra** | — | — |
| **Design** | Relationship graph layout, directed edge visualization, add-relationship bottom sheet form, relationship card component | 1d |
| **AI/ML** | LLM prompt for relationship auto-generation: story premise + character profiles → JSON array of relationship edges with source_character, target_character, description. Uses text generation adapter (GeminiAdapter). | 1d |

**Deliverables**: Users can define directional relationships between characters. AI auto-generate builds relationships from premise + character profiles. Relationships feed into the continuity engine.

---

### Slice 1.5 — Scene Studio (Builder + Scene Management)

| Field | Value |
|-------|-------|
| **Features** | F-005 |
| **Timeline** | Weeks 6–7 |
| **Est. effort** | ~16 person-days |
| **Depends on** | S-1.4, S-1.4b |
| **Status** | ✅ Implemented |

| Layer | Work Items | Effort | Status |
|-------|-----------|--------|--------|
| **Backend** | Scene CRUD API (create, update, delete, reorder, split, merge, auto-plan), duration estimation, dialogue save endpoint | 4d | ✅ |
| **Frontend** | **Scene Studio** — consolidated per-scene builder + scene management. 3-step wizard: Setup → Characters → Scene Studio. Main canvas: dialogue editor with swipe navigation. End drawer: draggable scene list (ReorderableListView), Auto-Plan + Add Scene buttons, edit opens bottom modal (`_SceneFormModal`), per-scene popup menu (split/merge/delete), character quick-switch, beautified Scene Details card (mood chips, transition flow, metric cards). Bottom modals: scene form (create/edit with FilterChips), generate modal (cost breakdown + export). Deep-link support (`?sceneId=`). Story Detail: scenes section navigates to Scene Studio, tapping scene card opens with that scene selected. | 9d | ✅ |
| **Design** | End drawer layout, scene form modal, generate modal, beautified Scene Details card, mood color mapping, metric cards | 2d | ✅ |
| **AI/ML** | LLM prompt for auto-plan (Gemini) | 1d | ✅ |

**Deliverables**: Self-contained Scene Studio with dialogue editing, swipe navigation, end drawer scene management (add/edit/reorder/auto-plan/split/merge/delete), bottom modal forms, and generate/export modal. Story Detail deep-links to specific scenes. Story Detail serves as the hub — Characters and Scene Studio are accessed from it and navigate back. Scene Planner screen removed — all functionality consolidated into Scene Studio.

---

### Slice 1.6 — (Absorbed into S-1.5)

The former Slice 1.6 (Dialogue Editor) has been consolidated into Slice 1.5. The Dialogue Editor screen no longer exists as a standalone screen — its functionality is now part of the Scene Studio per-scene builder. The Story Review & Launch screen has also been absorbed. The Generation Progress screen will be re-integrated as the bottom modal in Slice 1.11.

---

### Slice 1.7 — Prompt Engine

| Field | Value |
|-------|-------|
| **Features** | F-006 |
| **Timeline** | Weeks 8–11 |
| **Est. effort** | ~10 person-days |
| **Depends on** | S-1.5 (character data + dialogue data) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | PromptBuilder service (build_stage1_prompt: scene setting + all character visual descriptions + mood keywords; build_stage2_prompt: scene image + 2 character refs + full dialogue script + voice attributes + emotional context; refine_on_retry), ReferenceImageManager (select_refs with character-count logic, priority character detection, speaker-swap handling), model-specific token injection | 7d |
| **Frontend** | None — prompt assembly is internal; no user-facing prompt UI to build | — |
| **Infra** | Internal prompt template storage (PostgreSQL JSONB) — not user-exposed | 1d |

| **AI/ML** | Prompt engineering: design Stage 1 and Stage 2 prompt templates, character visual description → prompt token mapping, emotional context → performance direction mapping, reference image strategy design | 2d |

**Deliverables**: Structured prompts assembled for both stages. Reference images selected within model limits. All prompt engineering is internal and invisible to the user.

---

### Slice 1.8 — Stage 1: Scene Image Generation

| Field | Value |
|-------|-------|
| **Features** | F-007 |
| **Timeline** | Weeks 11–13 |
| **Est. effort** | ~14 person-days |
| **Depends on** | S-1.7 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Image model adapter (single provider for MVP: translate_prompt → provider-native format, generate_image, normalize_response; Gemini evaluated alongside other candidates), GenerationJob tracking (per-attempt metadata: model, provider, prompt, timing, cost), SQS message format + worker Lambda handler for Stage 1 jobs, retry logic (max 3, exponential backoff) | 6d |
| **Frontend** | Generation Progress screen (Stage 1 row: pending → stage1_running spinner → stage1_completed thumbnail), segment list with SegmentStatusBadge | 3d |
| **Infra** | SQS queue + DLQ for generation jobs, worker Lambda (Python 3.12, SQS trigger), R2 presigned URLs for upload | 3d |
| **Design** | SegmentStatusBadge (gray/blue/green/red), stage progress indicator, thumbnail loading skeleton | 1d |
| **AI/ML** | Image model provider evaluation and selection (including Gemini), prompt → image quality testing, retry parameter tuning | 1d |

**Deliverables**: Scene images generated from Stage 1 prompts. Progress visible in UI per segment. Retry with backoff on failure.

---

### Slice 1.9 — Stage 2: Video Generation

| Field | Value |
|-------|-------|
| **Features** | F-008 |
| **Timeline** | Weeks 12–15 |
| **Est. effort** | ~16 person-days |
| **Depends on** | S-1.8 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Video model adapter (single provider: translate_prompt → provider-native format, generate_video, normalize_response), Stage 2 worker Lambda handler, async progress polling (provider → status → R2 URL), retry logic (max 3), video metadata extraction (duration, resolution, fps, file size) | 7d |
| **Frontend** | Generation Progress screen (Stage 2 row: stage2_running with elapsed time → completed with play button), WebSocket event handling for `scene:preview`, `generation:error`, `story:complete` | 4d |
| **Infra** | WebSocket API on API Gateway, Lambda WebSocket handler, video storage in R2 with CDN, CloudFront or R2 public bucket for streaming | 3d |
| **Design** | Video generation progress animation (theater-curtain or stage-lighting), completion celebration | 1d |
| **AI/ML** | Video model provider evaluation and selection, dialogue audio sync quality testing, multi-character rendering quality assessment | 1d |

**Deliverables**: Animated video segments with dialogue audio and character performance. Generation progress streamed via WebSocket.

---

### Slice 1.10 — Continuity Engine

| Field | Value |
|-------|-------|
| **Features** | F-009 |
| **Timeline** | Weeks 13–15 |
| **Est. effort** | ~10 person-days |
| **Depends on** | S-1.8 (needs scene images to track) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | ContinuityStateManager service (initialize_state, get_continuity_context, update_after_segment, propagate_edit, summarize_state for 20+ segments, get_character_state), Redis caching layer (key patterns: `continuity:{story_id}`, `continuity:char:{story_id}:{char_id}`, `continuity:emotion:{story_id}`, TTL: 24h), PostgreSQL persistence (canonical copy) | 5d |
| **Frontend** | Downstream stale badges in Scene Studio end drawer, edit propagation confirmation dialog | 2d |
| **Infra** | ElastiCache Redis cluster (dev: single node; prod: cluster mode), Redis connection from Lambda via VPC | 2d |
| **Design** | Stale segment badge, continuity warning icon | 1d |
| **AI/ML** | — | — |

**Deliverables**: Continuity state maintained across segments. Emotional arc, character states, and plot summary tracked. Edit propagation working.

---

### Slice 1.11 — Generation Orchestrator

| Field | Value |
|-------|-------|
| **Features** | F-010 |
| **Timeline** | Weeks 14–17 |
| **Est. effort** | ~13 person-days |
| **Depends on** | S-1.7 (Prompt Engine), S-1.8 (Stage 1), S-1.9 (Stage 2), S-1.10 (Continuity) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | GenerationService (generate_story: plan segments, initialize continuity, enqueue all segments to SQS; generate_segment: fetch context → build prompts → Stage 1 → Stage 2 → validate → update continuity; get_progress; cancel_generation), segment lifecycle state machine, WebSocket event emission per stage transition, credit deduction on segment completion | 8d |
| **Frontend** | Generation progress integrated into Scene Studio generate modal (segment list with live status, overall progress bar, credit counter, cancel button), WebSocket connection with reconnection logic (exponential backoff, `lastSeq` resume), generate modal integration (cost breakdown, Start Generation button) | 3d |
| **Infra** | SQS visibility timeout tuning, Lambda concurrency limits, CloudWatch alarms on queue depth | 1d |
| **Design** | Generate modal layout, cost preview component, generation cancel confirmation dialog | 1d |
| **AI/ML** | — | — |

**Deliverables**: Users launch generation from Scene Studio generate modal, watch live progress per scene via WebSocket, and can cancel. Full pipeline orchestration working end-to-end.

---

### Slice 1.12 — Video Preview Player

| Field | Value |
|-------|-------|
| **Features** | F-011 |
| **Timeline** | Weeks 16–18 |
| **Est. effort** | ~8 person-days |
| **Depends on** | S-1.11 (needs generated segments to preview) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Video streaming endpoint (R2 presigned URLs or CDN), segment metadata endpoint | 1d |
| **Frontend** | Video player overlay triggered from Watch Full button in generate modal (VideoPlayer with play/pause/scrub/10s-skip/fullscreen, scene selector for individual scenes, segment info bar: scene name, duration, model, cost). No approval step — user decides when done. | 4d |
| **Infra** | CDN/caching config for video streaming, adaptive bitrate if needed | 1d |
| **Design** | Video player overlay chrome (Backstage Black background, Dramatic Crimson scrub bar), scene selector treatment, Watch Full → Export button pairing | 2d |
| **AI/ML** | — | — |

**Deliverables**: Users preview merged and individual scene videos from the Watch Full button in the generate modal. Full playback controls. No approval step — user decides when ready to export.

---

### Slice 1.13 — Editing & Export

| Field | Value |
|-------|-------|
| **Features** | F-012, F-013 |
| **Timeline** | Weeks 17–20 |
| **Est. effort** | ~11 person-days |
| **Depends on** | S-1.12 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Regeneration endpoint (full scene regeneration — no stage selection), scene reorder with continuity propagation, Merge All endpoint (video concatenation via FFmpeg, subtitle burn-in), ExportService (presigned download URLs, platform publish integration, audio-only extract, scene download) | 6d |
| **Frontend** | Export & Share screen triggered from generate modal Export button (download button, native share sheet, platform publish button). No aspect ratio, resolution, or subtitle options — all locked during story setup and Merge All. | 2d |
| **Infra** | FFmpeg Lambda layer for video processing, S3/R2 presigned URLs for downloads, export job queue | 2d |
| **Design** | Download/share confirmation, platform publish progress | 1d |
| **AI/ML** | — | — |

**Deliverables**: Users export final videos via download/share from the generate modal Export button. Merge All handles concatenation and subtitle burn-in — Export just delivers the finished file.

---

### Slice 1.14 — Onboarding & Templates

| Field | Value |
|-------|-------|
| **Features** | F-014 |
| **Timeline** | Weeks 18–20 |
| **Est. effort** | ~12 person-days |
| **Depends on** | S-1.3 (Dashboard), S-1.4 (Character Creator), S-1.5 (Scene Studio) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Template API (CRUD, seed templates: 5-8 starter templates), template → story pre-fill logic | 2d |
| **Frontend** | Onboarding Wizard (5-step flow: Welcome → Template → Characters → Dialogue → Generate, skip option, progress dots), Template Gallery screen (genre tabs, template grid, template detail modal/preview, "Start This Story" CTA) | 7d |
| **Infra** | — | — |
| **Design** | Onboarding wizard step designs (friendly, encouraging copy per branding guide), template card design with cover image + tagline + cast/scene count, template detail layout | 2d |
| **AI/ML** | Template content creation (premise, characters, dialogue lines) for seed templates | 1d |

**Deliverables**: First-time users guided through a 2-minute first story. Template gallery available for all users.

---

### Slice 1.15 — Credits & Content Moderation

| Field | Value |
|-------|-------|
| **Features** | F-015, F-016 |
| **Timeline** | Weeks 19–21 |
| **Est. effort** | ~14 person-days |
| **Depends on** | S-1.2 (Auth for user identity) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Credit system (grant 3 free credits on sign-up, deduct on generation/regeneration, balance API, transaction log), Stripe integration (credit pack purchase webhooks, payment intent handling), content moderation pipeline (input text filter: regex + ML classifier for hate speech/harassment/violence, output content scan on generated images/video, block/flag/reject workflow) | 7d |
| **Frontend** | Credit Management screen (balance display, credit pack grid with prices, transaction history), CreditBadge component (header + dashboard, color-coded: green/amber/red), Credit Deduction dialog (cost breakdown before generation), moderation error states (blocked message with explanation) | 5d |
| **Infra** | Stripe webhook endpoint, content moderation queue for human review (future) | 1d |
| **Design** | CreditBadge variants, credit pack cards (with "Best Value" badge on Studio), transaction history row, moderation notice design | 1d |
| **AI/ML** | Content moderation classifier training/evaluation (hate speech, harassment, violence detection) | — |

**Deliverables**: Credit system working end-to-end (grant → display → deduct → purchase). Content moderation filtering input and output.

---

### Slice 1.17 — AI Batch Story Generation

| Field | Value |
|-------|-------|
| **Features** | F-018 |
| **Timeline** | Weeks 20–21 |
| **Est. effort** | ~12 person-days |
| **Depends on** | S-1.4 (Character Creator), S-1.4b (Relationship Mapper), S-1.5 (Scene Studio) |
| **Blocks** | None |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | `StoryParserService` — new service class that accepts free-form text, builds an LLM prompt to parse into structured data (story metadata, characters, relationships, scenes, dialogue), and creates all rows in a single transaction. Endpoint: `POST /api/v1/stories/ai-generate` — accepts free-form text, returns generated story structure JSON. No media generation — only structural data. Error handling for incomplete/ambiguous input with sensible defaults. | 5d |
| **Frontend** | New Story Setup path selection (two path cards: "Guided Wizard" and "AI Generate Story"), AI Story Input screen (large text area, character count, tip card, "Generate Story" button with animated progress overlay), AI-Generated Story Review screen (story summary, characters section, relationships section, scenes with dialogue, edit buttons per section, "Start Building" CTA). | 5d |
| **Infra** | — | — |
| **Design** | Path selection cards, text area layout, progress overlay animation, AI-generated review screen layout (collapsible sections, element cards) | 2d |
| **AI/ML** | LLM prompt for free-form story parsing: accepts raw text → extracts structured JSON with title, premise, genre, characters (name, role, visual, voice, personality), relationships (from, to, description), scenes (title, setting, characters_present, dialogue lines with speaker and emotion). Uses text generation adapter (GeminiAdapter). Prompt engineering for handling varying detail levels: short prompts get sensible defaults, long prompts are fully parsed. | 1d |

**Deliverables**: Users can choose the "AI Generate Story" path, type a free-form story description, and receive a fully structured story with characters, relationships, scenes, and dialogue — ready for review and manual media generation.

---

### Slice 1.16 — Beta, Polish & Launch

| Field | Value |
|-------|-------|
| **Features** | All Phase 1 (F-001 through F-018) |
| **Timeline** | Weeks 21–24 |
| **Est. effort** | ~20 person-days |
| **Depends on** | S-1.15 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Performance optimization (DB query tuning, Redis caching, Lambda cold start mitigation), error handling hardening, API rate limiting, free tier throttling (lowest-priority SQS queue) | 5d |
| **Frontend** | End-to-end user journey testing, screen state checklist (loading/empty/error/offline/credit-exhausted per [Screens](screens.md#screen-state-checklist)), Flutter performance profiling, crash fixing via Crashlytics | 6d |
| **Infra** | Production environment setup (separate AWS account, RDS/Aurora, ElastiCache, R2 production bucket, CloudFront CDN), Terraform production config, DB backup strategy, monitoring dashboards (CloudWatch) | 4d |
| **Design** | UI polish pass (consistent spacing, animation timing, micro-interactions), app icon, splash screen final, App Store / Play Store screenshots | 3d |
| **AI/ML** | Prompt template refinement from beta feedback, model provider reliability assessment, cost-per-segment monitoring | 2d |

**Deliverables**: Invite-only beta (50 free credits per tester), feedback collection, bug fixes, public launch with 3-credit free tier and credit packs available.

---

## Phase 2 — Growth: Model Abstraction & Power Features

**Goal**: Multi-model platform with abstraction layer, cast library, full monetization, and collaboration.

**Features**: F-101 through F-106 (6 features)  
**Target**: Q2 – Q3 2027

---

### Slice 2.1 — Model Abstraction Layer

| Field | Value |
|-------|-------|
| **Features** | F-101 |
| **Timeline** | Weeks 25–28 (4 weeks) |
| **Est. effort** | ~20 person-days |
| **Depends on** | Phase 1 complete |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | ModelRouter service (route by label, resolve provider, fallback logic), Adapter pattern formalization (BaseModelAdapter ABC with `get_capabilities()` declaring image_generation / video_generation / text_generation support; adapters: KlingAdapter with generate_image + generate_video, VeoAdapter with generate_video, SoraAdapter with generate_video, GeminiAdapter with generate_image + generate_text; all adapters implement translate_prompt, check_health), text generation routing (transparent: cheapest capable provider for auto-segmentation and character suggestions), ModelProvider config in DB (with capabilities field), provider health monitoring with auto-fallback, cost tracking per model tier | 8d |
| **Frontend** | Model Selector screen (3 model cards: Spotlight/Limelight/Premiere with capability tags, speed estimate, per-segment credit cost, sample thumbnail, auto-recommend badge), ModelChip component update (show selected tier with cost), tier-gated UI (free: Spotlight only, premium models show upgrade prompt) | 6d |
| **Infra** | Additional provider API keys in Secrets Manager, provider-specific VPC endpoints if needed, rate limit monitoring per provider | 2d |
| **Design** | Model card design (capability tags, speed indicator, cost badge), ModelChip variants per tier, upgrade prompt overlay | 2d |
| **AI/ML** | Provider evaluation (Kling, Veo, Sora, Gemini — quality benchmarks, cost analysis, capability mapping to Spotlight/Limelight/Premiere labels for image/video; Gemini text generation capability evaluation for auto-segmentation and character suggestions), fallback routing rules | 2d |

---

### Slice 2.2 — Cast Library

| Field | Value |
|-------|-------|
| **Features** | F-102 |
| **Timeline** | Weeks 28–31 (3 weeks) |
| **Est. effort** | ~14 person-days |
| **Depends on** | S-2.1 (model abstraction for auto-casting suggestions) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | CharacterService additions (is_cast_member flag, list_cast_library with search/filter, add_to_cast_library, import to story, suggest_characters via text generation adapter), free tier limit enforcement (5 cast members) | 5d |
| **Frontend** | Cast Library screen (search bar, sort/filter, 2-column grid of CharacterCards with story usage count, import to story flow), Character Detail screen (full profile: reference images gallery, voice profile, personality, stories used in, actions), standalone Character Creator (outside wizard), auto-casting suggestions on New Story Setup | 6d |
| **Infra** | — | — |
| **Design** | Cast Library grid layout, Character Detail layout, auto-casting suggestion card, import confirmation | 2d |
| **AI/ML** | Auto-casting via text generation adapter: premise → character suggestion prompt, cast library search relevance | 1d |

---

### Slice 2.3 — Monetization (Full)

| Field | Value |
|-------|-------|
| **Features** | F-104 |
| **Timeline** | Weeks 30–33 (3 weeks) |
| **Est. effort** | ~16 person-days |
| **Depends on** | F-015 (basic credits), S-2.1 (model tier pricing) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Subscription management (Stripe Billing integration: plan creation, upgrade/downgrade with proration, cancel with grace period), payment failure dunning workflow (retry 3d, 7d, pause 30d), credit rollover/expiry logic (free: 30d, purchased: 12mo, subscription: 1-2mo rollover), Apple/Google IAP integration for mobile, referral system (give 5, get 5 with validation), fraud prevention (device fingerprinting, promo code validation) | 8d |
| **Frontend** | Subscription Management screen (current plan card, plan comparison with feature checklists, upgrade/downgrade buttons with proration detail, billing info, invoice history), Credit Management screen enhancements (subscription credits vs. purchased credits separation, top-up at subscription rate), referral UI, dunning notifications | 6d |
| **Infra** | Stripe webhook hardening (idempotency, retry), App Store Connect / Google Play Console setup for IAP | 1d |
| **Design** | Plan comparison cards, subscription badge variants, payment method UI, dunning email templates | 1d |
| **AI/ML** | — | — |

---

### Slice 2.4 — Quality Validator

| Field | Value |
|-------|-------|
| **Features** | F-103 |
| **Timeline** | Weeks 28–30 (2 weeks) |
| **Est. effort** | ~10 person-days |
| **Depends on** | S-2.1 (multi-model data for validation baselines) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | QualityValidator service (validate_scene_image: character presence comparison, resolution check; validate_video: dialogue transcription + line detection ≥80%, lip-sync assessment, resolution/fps check; score_output 0.0-1.0; check_retry_eligibility), quality thresholds per model tier, retry budget management | 6d |
| **Frontend** | Quality score badge on scenes in video player overlay, quality breakdown tooltip (characters: ✓, dialogue: 92%, lip-sync: good), inline quality indicators during generation | 3d |
| **Infra** | — | — |
| **Design** | Quality badge (color-coded by score range), quality breakdown tooltip | 1d |
| **AI/ML** | Character presence detection model, dialogue transcription accuracy evaluation, lip-sync quality heuristics | — |

---

### Slice 2.5 — Team Collaboration

| Field | Value |
|-------|-------|
| **Features** | F-105 |
| **Timeline** | Weeks 33–37 (4 weeks) |
| **Est. effort** | ~18 person-days |
| **Depends on** | S-2.2 (Cast Library for shared characters) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Team workspace API (invite by email, accept/decline, role management, member removal), shared story access control (owner/editor/viewer permissions enforced on all endpoints), activity feed (who edited what, comments, generations), comment system (timestamped comments on scenes/dialogue lines, resolve workflow, notifications) | 8d |
| **Frontend** | Team Workspace screen (member list with role badges, invite form, pending invites, shared stories grid, activity feed), Comment & Review screen (video player with comment markers on timeline, comment thread with reply/resolve, comment input with timestamp attachment), role-based UI gating (viewer: no edit buttons) | 7d |
| **Infra** | Email notification service (SES or SendGrid) for invites and activity | 1d |
| **Design** | Team member card, invite flow, activity feed items, comment thread design, role badges | 2d |
| **AI/ML** | — | — |

---

### Slice 2.6 — Subtitles & Polish

| Field | Value |
|-------|-------|
| **Features** | F-106 |
| **Timeline** | Weeks 36–38 (2 weeks) |
| **Est. effort** | ~8 person-days |
| **Depends on** | S-2.1 (video output from multiple models) |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Subtitle generation (dialogue script → SRT/VTT with timing from pacing data), burn-in rendering during Merge All (FFmpeg subtitle filter), SRT file download endpoint | 3d |
| **Frontend** | Subtitle editor (inline text editing per line, timing adjustment, preview with video sync), subtitle preferences accessible from Merge All flow | 3d |
| **Infra** | — | — |
| **Design** | Subtitle editor layout, burn-in style options (font, size, position, background) | 1d |
| **AI/ML** | — | — |

---

## Phase 3 — Advanced: Global Reach, Interactive, Enterprise

**Goal**: Multi-language dubbing, branching stories, API access, and web platform.

**Features**: F-201 through F-204 (4 features)  
**Target**: Q4 2027 – Q1 2028

---

### Slice 3.1 — Multi-Language Dubbing

| Field | Value |
|-------|-------|
| **Features** | F-201 |
| **Timeline** | Weeks 39–43 (5 weeks) |
| **Est. effort** | ~22 person-days |
| **Depends on** | Phase 2 complete |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Dubbing pipeline (dialogue translation → TTS with voice characteristic preservation per language → lip-sync adaptation per language), language-specific model routing, per-language quality scoring, dubbing job queue | 9d |
| **Frontend** | Multi-Language Dubbing screen (language selector: multi-select from 50+, per-language per-segment preview, voice preservation toggle, lip-sync quality indicator, CostPreview per language, Generate All button, export per language) | 7d |
| **Infra** | Additional TTS provider integration, translation API setup | 2d |
| **Design** | Language selector grid, dub preview player, quality indicator per language | 2d |
| **AI/ML** | Translation quality evaluation, voice characteristic preservation model, lip-sync adaptation heuristics | 2d |

---

### Slice 3.2 — Branching Dialogue

| Field | Value |
|-------|-------|
| **Features** | F-202 |
| **Timeline** | Weeks 43–48 (5 weeks) |
| **Est. effort** | ~20 person-days |
| **Depends on** | S-3.1 |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Branch data model (choice points, branch relationships, branch-specific continuity states), branch generation (generate all branches independently or on-demand), interactive export format (JSON with video segments + choice metadata) | 8d |
| **Frontend** | Branching Dialogue Editor (visual tree diagram: nodes = scenes, edges = choices; choice point editor: define choice text + character + target scenes; branch preview per path; generate branches individually or all), interactive mode preview (simulated viewer with choice buttons), export as interactive video | 8d |
| **Infra** | — | — |
| **Design** | Branch tree visualization (horizontal layout), choice point node design, interactive preview player | 3d |
| **AI/ML** | — | — |

---

### Slice 3.3 — API & Enterprise

| Field | Value |
|-------|-------|
| **Features** | F-203 |
| **Timeline** | Weeks 48–52 (4 weeks) |
| **Est. effort** | ~18 person-days |
| **Depends on** | Phase 2 complete |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | REST API (public endpoints with API key auth, rate limiting per key, usage analytics, webhook callbacks for generation events), SDK wrappers (JS/TS, Python), SSO integration (SAML/OIDC metadata upload, domain verification, enforced SSO), white-label config (custom watermark, branded footer, color override) | 8d |
| **Frontend** | API & Enterprise screen (API keys table: create/revoke with permission scopes, usage dashboard: calls/day, credits consumed, error rate, latency p50/p95; webhook config; SSO setup wizard; white-label settings) | 6d |
| **Infra** | API Gateway usage plans + API keys, dedicated enterprise VPC/sub-account option, SSO identity provider integration | 2d |
| **Design** | API key table, usage graph dashboards, SSO setup wizard steps | 2d |
| **AI/ML** | — | — |

---

### Slice 3.4 — Web App & Template Marketplace

| Field | Value |
|-------|-------|
| **Features** | F-204 |
| **Timeline** | Weeks 52–58 (6 weeks) |
| **Est. effort** | ~20 person-days |
| **Depends on** | All prior slices |

| Layer | Work Items | Effort |
|-------|-----------|--------|
| **Backend** | Template marketplace API (submit, review, publish, browse with filters, remix, creator revenue share tracking), deep linking support (story URLs) | 4d |
| **Frontend** | Responsive Flutter web build (desktop/tablet layouts: multi-column dashboard, two-pane dialogue editor, sidebar segment selector, full-canvas branch tree), keyboard shortcuts, Template Marketplace screen (browse by genre/cast/duration, submit template flow, one-click remix, creator analytics), deep link handling | 10d |
| **Infra** | Flutter web hosting (CloudFront + S3 or Vercel/Netlify), custom domain + SSL, PWA service worker | 3d |
| **Design** | Desktop/tablet layout adaptations (responsive grid, sidebar panels), marketplace card design, creator dashboard | 3d |
| **AI/ML** | — | — |

---

## Success Metrics by Phase

### Phase 1 — MVP
- Average story generation (5 scenes): <5 minutes
- Stage 1: <5 seconds per scene | Stage 2: <45 seconds per 30s segment
- First-segment retry rate: <20%
- Beta user satisfaction: >4/5 | Beta → paid conversion intent: >25%

### Phase 2 — Growth
- 3 active model providers behind abstraction layer
- Average cast library size: >10 characters per active user
- Team workspace adoption: >15% of paid users
- Monthly churn: <8% | Gross margin: >60%

### Phase 3 — Advanced
- Languages supported: 50+
- Multi-language dubbing adoption: >20% of Pro+ users
- API integration partners: >10 | Enterprise contracts: >5
- Stories published directly to social platforms: >10K/month

---

## Summary

| Phase | Slices | Timeline | Features | Key Output |
|-------|--------|----------|----------|-----------|
| **1 — MVP** | 18 | Q4 2026 – Q1 2027 | F-001 – F-018 | Working product, beta users, first revenue |
| **2 — Growth** | 6 | Q2 – Q3 2027 | F-101 – F-106 | Multi-model platform, paying users, team adoption |
| **3 — Advanced** | 4 | Q4 2027 – Q1 2028 | F-201 – F-204 | Global reach, interactive stories, B2B revenue |

Dramatix's phased approach delivers video from day one while building the model abstraction and character continuity moats that defend against big-tech competition.
