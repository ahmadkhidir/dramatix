# Dramatix Technical Architecture

## Purpose
Technical architecture for Dramatix — two-stage video generation pipeline, multi-character continuity, model abstraction, infrastructure, and service design. For the product concept, see [README](README.md). For the data model, see [Schema](schema.md).

**Architecture Version**: 2.3 — FastAPI + Terraform + SQLModel + Versioned API  
**Last Updated**: 2026-06-08

---

## System Overview

Dramatix is a **two-stage generation platform** with a Flutter mobile frontend and a **Python/FastAPI backend** deployed on AWS Lambda via the Mangum adapter. The backend is organized as **modular, injectable service classes** — each responsible for a single domain.

```mermaid
graph TD
    subgraph User["User Layer (Flutter Mobile)"]
        INPUT["Story Input<br/>Premise, Characters, Dialogue"]
        PREVIEW["Preview & Edit"]
        EXPORT["Export & Share"]
    end

    subgraph API["API Layer (FastAPI + Mangum → Lambda)"]
        ROUTER_FAST["FastAPI Router<br/>REST + WebSocket"]
    end

    subgraph Core["Core Services (Python Classes)"]
        STORY_SVC["StoryService"]
        CHAR_SVC["CharacterService"]
        PLANNER["ScenePlanner"]
        PROMPT["PromptBuilder"]
        CONTINUITY["ContinuityStateManager"]
        REF_MGR["ReferenceImageManager"]
    end

    subgraph Generation["Generation Pipeline"]
        GEN_SVC["GenerationService<br/>Orchestrator"]
        STAGE1["Stage 1: Scene Image Gen"]
        STAGE2["Stage 2: Video Gen"]
        VALIDATOR["QualityValidator"]
    end

    subgraph Abstraction["Model Abstraction Layer"]
        ROUTER_MODEL["ModelRouter"]
        ADAPTER_A["Adapter: spotlight"]
        ADAPTER_B["Adapter: limelight"]
        ADAPTER_N["Adapter: Model N"]
    end

    subgraph Data["Data Layer"]
        PG["PostgreSQL<br/>(RDS / Aurora)"]
        REDIS["Redis<br/>(ElastiCache)"]
        R2["Cloudflare R2<br/>(Object Store + CDN)"]
    end

    INPUT --> ROUTER_FAST
    ROUTER_FAST --> STORY_SVC
    ROUTER_FAST --> CHAR_SVC
    STORY_SVC --> PG
    CHAR_SVC --> PG
    ROUTER_FAST --> GEN_SVC
    GEN_SVC --> PLANNER
    GEN_SVC --> PROMPT
    GEN_SVC --> CONTINUITY
    GEN_SVC --> REF_MGR
    PROMPT --> STAGE1
    STAGE1 --> STAGE2
    STAGE1 --> REF_MGR
    STAGE2 --> VALIDATOR
    VALIDATOR -->|Pass| R2
    VALIDATOR -->|Fail| PROMPT
    STAGE1 --> ROUTER_MODEL
    STAGE2 --> ROUTER_MODEL
    ROUTER_MODEL --> ADAPTER_A
    ROUTER_MODEL --> ADAPTER_B
    ROUTER_MODEL --> ADAPTER_N
    CONTINUITY --> REDIS
    PREVIEW --> EXPORT
```

---

## Technology Stack

See [README](README.md#technology-stack) for the full stack table. Additional infrastructure components:

| Layer | Choice | Notes |
|-------|--------|-------|
| **API Gateway** | AWS API Gateway | HTTP API proxy to Lambda; WebSocket API for generation progress streaming |
| **Monitoring** | AWS CloudWatch + Firebase Crashlytics | Lambda logs/metrics + Flutter crash reporting |
| **Local Dev** | Docker Compose | Full stack: FastAPI + PostgreSQL + Redis + MinIO (S3-compat) + worker |

---

## Service Architecture

Every core capability is implemented as a **Python class** with a single responsibility, injected via FastAPI's dependency injection. All services extend `BaseService`.

```mermaid
classDiagram
    class BaseService {
        <<abstract>>
    }
    BaseService <|-- StoryService
    BaseService <|-- CharacterService
    BaseService <|-- ScenePlanner
    BaseService <|-- PromptBuilder
    BaseService <|-- ContinuityStateManager
    BaseService <|-- ReferenceImageManager
    BaseService <|-- ModelRouter
    BaseService <|-- QualityValidator
    BaseService <|-- GenerationService
    BaseService <|-- CharacterRelationshipService
    BaseService <|-- StoryParserService
    BaseService <|-- ExportService
```

### Dependency Graph

```mermaid
graph TD
    subgraph "API Layer"
        STORIES["/api/v1/stories"]
        CHARS["/api/v1/characters"]
        RELS["/api/v1/stories/{id}/relationships"]
        SCENES["/api/v1/scenes"]
        GEN["/api/v1/generation"]
        AI_GEN["/api/v1/stories/ai-generate"]
        EXPORT["/api/v1/exports"]
        WS["/ws"]
    end
    subgraph "CRUD Services"
        StorySvc["StoryService"]
        CharSvc["CharacterService"]
        CharRelSvc["CharacterRelationshipService"]
        StoryParserSvc["StoryParserService"]
        ExportSvc["ExportService"]
    end
    subgraph "Orchestration"
        GenSvc["GenerationService"]
    end
    subgraph "Core Services"
        Planner["ScenePlanner"]
        PromptBld["PromptBuilder"]
        Continuity["ContinuityStateManager"]
        RefMgr["ReferenceImageManager"]
        Router["ModelRouter"]
        Validator["QualityValidator"]
    end
    subgraph "Adapters"
        Kling["KlingAdapter"]
        Veo["VeoAdapter"]
        Sora["SoraAdapter"]
        Gemini["GeminiAdapter"]
    end
    STORIES --> StorySvc
    CHARS --> CharSvc
    RELS --> CharRelSvc
    SCENES --> StorySvc
    GEN --> GenSvc
    AI_GEN --> StoryParserSvc
    EXPORT --> ExportSvc
    WS --> GenSvc
    StoryParserSvc --> GenSvc
    StoryParserSvc -.->|"text gen"| Router
    GenSvc --> Planner
    GenSvc --> PromptBld
    GenSvc --> Continuity
    GenSvc --> RefMgr
    GenSvc --> Router
    Planner -.->|"text gen"| Router
    CharSvc -.->|"text gen"| Router
    GenSvc --> Validator
    PromptBld --> RefMgr
    PromptBld --> Continuity
    Router --> Kling
    Router --> Veo
    Router --> Sora
    Router --> Gemini
```

### Service Responsibilities

| Service | Responsibility | Dependencies |
|---------|---------------|--------------|
| **StoryService** | CRUD lifecycle for stories — create, retrieve, update, delete, list, duplicate | PostgreSQL |
| **CharacterService** | Character profiles, cast library management, reference image upload/generation, AI character generation from story premise (`generate_characters()` — builds LLM prompt from premise/genre, requests JSON array, creates Character rows). Character relationships are handled by CharacterRelationshipService — no relationship management here. | PostgreSQL, R2/MinIO, ModelRouter (text gen) |
| **CharacterRelationshipService** | CRUD for directional character relationships within a story. AI auto-generate relationships from story premise + character profiles via LLM prompt (`auto_generate_relationships()`). Enforces unique constraint per `(story_id, from_character_id, to_character_id)`. | PostgreSQL, ModelRouter (text gen) |
| **CharacterService** (API) | Provides `POST /api/v1/characters/auto-generate` endpoint for AI-driven character generation. Accepts `story_id` and `count` (1-4), verifies story ownership, fetches premise/genre from StoryService, calls `generate_characters()` which builds an LLM prompt and parses the JSON response into Character rows. Uses GeminiAdapter for text generation (same pattern as ScenePlanner.auto_plan). | StoryService, ModelRouter (text gen) |
| **ScenePlanner** | Breaks stories into scenes; supports reorder, split, merge, auto-segment via LLM (text generation adapter). Character suggestions during scene planning also use text generation. Relationship context from CharacterRelationshipService provides richer character dynamics. | ModelRouter (text gen), CharacterRelationshipService |
| **StoryParserService** | Accepts free-form story text and parses it into structured data via LLM — story metadata, characters, character relationships, scenes, and dialogue in a single transaction. Used by the AI Batch Story Generation path (`POST /api/v1/stories/ai-generate`). No media generation. | ModelRouter (text gen), StoryService |
| **PromptBuilder** | Assembles Stage 1 (scene image) and Stage 2 (video) prompts from scene, character, and continuity data. Incorporates relationship context from CharacterRelationshipService for richer character dynamics. Handles retry refinement | ContinuityStateManager, ReferenceImageManager, CharacterRelationshipService |
| **ContinuityStateManager** | Maintains story continuity across segments — cached in Redis, persisted in PostgreSQL. Tracks emotional state, last action, character states, plot summary | Redis, PostgreSQL |
| **ReferenceImageManager** | Selects reference images for each generation call (max 3: scene image + up to 2 character refs). Handles speaker-swap and character-change detection | — |
| **ModelRouter** | Routes generation requests: user-facing tier labels (Spotlight/Limelight/Premiere) for image/video; transparent routing for text generation (auto-segmentation, character suggestions) to cheapest capable provider. Handles fallback routing on provider failure | PostgreSQL, BaseModelAdapter instances |
| **QualityValidator** | Evaluates generated output quality; determines retry eligibility with defined thresholds (missing characters, dialogue detection, lip-sync, resolution) | — |
| **GenerationService** | Central orchestrator — coordinates all services through the two-stage pipeline. Manages segment lifecycle and WebSocket progress streaming | All core services, SQS |
| **ExportService** | Generates presigned download URLs, handles platform publish integration (TikTok, Instagram, YouTube OAuth), audio-only extract, and individual scene downloads. Video assembly and subtitle burn-in are handled by Merge All in the generation pipeline — Export only delivers the finished file. | PostgreSQL, R2/MinIO |

### Adapter Pattern

All AI provider adapters implement `BaseModelAdapter` with methods: `generate_image`, `generate_video`, `generate_text`, `translate_prompt`, `check_health`, `get_capabilities`. Each adapter's `get_capabilities()` declares which generation stages the model supports — `image_generation` (Stage 1 scene images), `video_generation` (Stage 2 animated video), `text_generation` (LLM-assisted scene auto-segmentation and character suggestions), or any combination. Implementations: `KlingAdapter` (image + video), `VeoAdapter` (video), `SoraAdapter` (video), `GeminiAdapter` (image + text) in `backend/app/adapters/`.

---

## Core Components (Pipeline)

### Continuity Context Payload

Each generation call receives this structured context:

```json
{
  "segment": { "index": 3, "total": 8 },
  "previous_scene": {
    "image_url": "scene_2.png",
    "summary": "John and Sarah arguing in the kitchen. Sarah storms out.",
    "emotional_state": "tense, unresolved",
    "last_speaker": "Sarah",
    "last_action": "Sarah exits left"
  },
  "next_scene_hint": {
    "summary": "John at the bar, confiding in Mike.",
    "mood_shift": "tense → melancholic"
  },
  "current_scene": {
    "setting_description": "Dimly lit bar, evening",
    "characters_present": ["John", "Mike", "Bartender (background)"],
    "primary_speaker": "John",
    "primary_listener": "Mike",
    "dialogue_preview": "John vents about the argument"
  }
}
```

### Reference Image Selection

The ReferenceImageManager dynamically selects which reference images (max 3) to include in each generation call:

```mermaid
graph TD
    SEG["Incoming segment request"]
    SEG --> COUNT{"Character count<br/>in scene?"}
    COUNT -->|"0 chars"| R0["Refs: Scene Image only<br/>(establishing shot)"]
    COUNT -->|"1 char"| R1["Refs: Scene Image<br/>+ Character A"]
    COUNT -->|"2 chars"| R2["Refs: Scene Image<br/>+ Character A + Character B"]
    COUNT -->|"3+ chars"| R3["Refs: Scene Image<br/>+ Primary Speaker<br/>+ Primary Listener"]
    R0 --> STAGE1["To Stage 1: Scene Image Gen"]
    R1 --> STAGE1
    R2 --> STAGE1
    R3 --> STAGE1
```

### Model Abstraction Layer

The ModelRouter hides underlying AI providers behind user-friendly labels:

```mermaid
graph TD
    USER["User selects:<br/>spotlight / limelight / premiere"]
    ROUTER_MODEL["ModelRouter Service"]
    USER --> ROUTER_MODEL
    ROUTER_MODEL -->|"spotlight<br/>Balanced quality & speed"| ADAPTER_A["KlingAdapter"]
    ROUTER_MODEL -->|"limelight<br/>Best expressive faces"| ADAPTER_B["VeoAdapter"]
    ROUTER_MODEL -->|"premiere<br/>Best cinematic quality"| ADAPTER_C["SoraAdapter"]
    ADAPTER_A --> API_A["Kling API"]
    ADAPTER_B --> API_B["Veo API"]
    ADAPTER_C --> API_C["Sora API"]
    ROUTER_MODEL -->|"Stage 1 Image Gen<br/>(cross-tier)"| ADAPTER_D["GeminiAdapter<br/>(image + text)"]
    ROUTER_MODEL -->|"Text Gen (LLM)<br/>auto-seg, char suggestions"| ADAPTER_D
    ADAPTER_D --> API_D["Gemini API"]
```

### Two-Stage Generation Pipeline

```mermaid
flowchart TD
    A["User submits story:<br/>premise + characters + scenes"] --> B["GenerationService<br/>plans segment sequence"]
    B --> C{"Segment index = 1?<br/>(first segment)"}
    C -->|Yes| D["Stage 1: Generate scene image<br/>from character refs + description<br/>(no previous scene)"]
    C -->|No| E["Stage 1: Generate scene image<br/>from previous scene image +<br/>char refs + context"]
    D --> F["Stage 2: Generate video<br/>from scene image + char refs<br/>+ dialogue + context"]
    E --> F
    F --> G{"QualityValidator:<br/>acceptable?"}
    G -->|No| H{"Retry count<br/>< threshold?"}
    H -->|Yes| I["Adjust prompt params<br/>+ regenerate"]
    I --> C
    H -->|No| J["Flag for user review"]
    G -->|Yes| K{"More segments?"}
    K -->|Yes| L["ContinuityStateManager:<br/>save scene image as<br/>'previous' for next segment"]
    L --> C
    K -->|No| M["ExportService:<br/>assemble final story"]
    M --> N["Deliver to user"]
```

**Edge Cases & Handling:**

| Scenario | Strategy |
|----------|----------|
| **Establishing shot (0 characters)** | Stage 1 generates scene image only. Stage 2 uses scene image + 0 character refs — pure environmental video. |
| **Solo monologue (1 character)** | Stage 1: previous scene + 1 character ref → scene image. Stage 2: scene image + 1 character ref → video. |
| **Dialogue (2 characters)** | Full pipeline with both character refs. Most common case. |
| **Group scene (3+ characters)** | Scene image contains all characters. Video model receives only the 2 priority refs. |
| **Character introduction (first appearance)** | Character ref passed alone — no "previous scene" inertia. |
| **Scene transition (location change)** | Previous scene image still provides character anchoring; new setting overrides background. |
| **Emotional shift (same location)** | Emotional context cues Stage 1 to adjust lighting/mood; Stage 2 picks up the shift. |

---

## Sequence Diagrams

### Two-Stage Segment Generation

```mermaid
sequenceDiagram
    participant User
    participant UI as Flutter Frontend
    participant API as FastAPI (Lambda)
    participant GenSvc as GenerationService
    participant Planner as ScenePlanner
    participant Prompt as PromptBuilder
    participant Continuity as ContinuityStateManager
    participant RefMgr as ReferenceImageManager
    participant Router as ModelRouter
    participant ImgAPI as Image Model API
    participant VidAPI as Video Model API
    participant Validator as QualityValidator
    participant Store as Cloudflare R2

    User->>UI: Submit story with characters + dialogue
    UI->>API: POST /api/v1/generation/stories/{id}
    API->>GenSvc: generate_story(story_id)
    GenSvc->>Planner: plan_scenes(story_id)
    Planner-->>GenSvc: Scene plan + segmentation
    GenSvc->>Continuity: initialize_state(story_id)

    loop For each segment
        GenSvc->>Continuity: get_continuity_context(story_id, index)
        Continuity-->>GenSvc: Previous scene + emotional state + next scene hint
        GenSvc->>RefMgr: select_refs(scene, context)
        RefMgr-->>GenSvc: Scene image + char refs (0-2)
        GenSvc->>Prompt: build_stage1_prompt(segment, context)
        Prompt-->>GenSvc: Image generation prompt
        GenSvc->>Router: route("spotlight", "stage1", prompt)
        Router->>ImgAPI: Generate scene image
        ImgAPI-->>Router: Scene image
        Router-->>GenSvc: Scene image URL
        GenSvc->>Prompt: build_stage2_prompt(segment, scene_image, context)
        Prompt-->>GenSvc: Video generation prompt
        GenSvc->>Router: route("spotlight", "stage2", prompt)
        Router->>VidAPI: Generate video segment
        VidAPI-->>Router: Video segment
        Router-->>GenSvc: Video URL
        GenSvc->>Validator: validate_video(video_url, dialogue)
        Validator-->>GenSvc: Pass / Fail
        alt Pass
            GenSvc->>Store: Save scene image + video
            GenSvc->>Continuity: update_after_segment(segment, scene_image)
            GenSvc-->>API: Return scene preview
            API-->>UI: Scene preview (via WebSocket)
            UI-->>User: Play scene
        else Fail
            GenSvc->>Prompt: refine_on_retry(failed_prompt, reason)
            Note over GenSvc,Router: Retry failed stage only
        end
    end
    API-->>UI: All segments complete
    UI-->>User: Story ready for export
```

### Model Abstraction & Routing

```mermaid
sequenceDiagram
    participant GenSvc as GenerationService
    participant Router as ModelRouter
    participant Adapter as BaseModelAdapter
    participant Provider as External AI API
    participant Fallback as FallbackAdapter

    GenSvc->>Router: route(model_label="spotlight", stage="video", request)
    Router->>Router: Resolve spotlight → Provider mapping
    alt Primary provider available
        Router->>Adapter: forward_request(request)
        Adapter->>Adapter: translate_prompt(dramatix_format)
        Adapter->>Provider: API call (provider-native format)
        Provider-->>Adapter: Response
        Adapter->>Adapter: normalize_response()
        Adapter-->>Router: Normalized result
    else Primary provider down / rate-limited
        Router->>Fallback: Route to fallback provider
        Fallback->>Provider: API call (alternate provider)
        Provider-->>Fallback: Response
        Fallback-->>Router: Normalized result
    end
    Router-->>GenSvc: Return result
```

---

## Data Model

Dramatix uses a **relational PostgreSQL schema** with proper foreign keys, constraints, and indexes. For the full ER diagram, entity definitions (JSON Schema 2020-12), relationships, and DDL, see [Schema](schema.md).

Key design decisions: UUID primary keys, JSONB for flexible attributes, TIMESTAMPTZ everywhere, Alembic migrations, SQLModel + asyncpg.

---

## Infrastructure

```mermaid
graph TD
    subgraph Client["Client"]
        FLUTTER["Flutter App<br/>iOS + Android"]
    end
    subgraph Auth["Authentication"]
        FIREBASE["Firebase Auth<br/>JWT issuance"]
    end
    subgraph AWS["AWS eu-central-1"]
        APIGW["API Gateway<br/>HTTP API + WebSocket"]
        LAMBDA_API["Lambda (Python 3.12)<br/>FastAPI + Mangum<br/>REST + WebSocket handler"]
        SQS["SQS<br/>Generation Queue<br/>+ DLQ"]
        LAMBDA_WORKER["Lambda (Python 3.12)<br/>Generation Worker"]
        RDS["RDS PostgreSQL<br/>(or Aurora Serverless v2)"]
        ELASTICACHE["ElastiCache Redis<br/>Continuity State<br/>Prompt Templates"]
        PROXY["RDS Proxy<br/>Connection Pooling"]
    end
    subgraph Storage["Storage"]
        R2["Cloudflare R2<br/>Videos + Images<br/>Zero egress"]
    end
    subgraph CI["CI/CD"]
        GHA["GitHub Actions"]
        TF["Terraform<br/>plan + apply"]
    end
    FLUTTER -->|"JWT"| FIREBASE
    FLUTTER -->|"REST /api/v1/"| APIGW
    FLUTTER -->|"WebSocket"| APIGW
    APIGW -->|"verify JWT"| FIREBASE
    APIGW -->|"HTTP proxy"| LAMBDA_API
    APIGW -->|"WS route"| LAMBDA_API
    LAMBDA_API --> RDS
    LAMBDA_API --> ELASTICACHE
    LAMBDA_API --> SQS
    LAMBDA_API --> R2
    SQS --> LAMBDA_WORKER
    LAMBDA_WORKER --> RDS
    LAMBDA_WORKER --> ELASTICACHE
    LAMBDA_WORKER --> R2
    RDS --> PROXY
    FLUTTER -->|"stream / download"| R2
    GHA --> TF
    TF --> AWS
```

---

## WebSocket Protocol: Generation Progress Streaming

Streams generation status to the Flutter client without polling.

- **Endpoint**: `wss://api.dramatix.com/ws?token=<JWT>`
- **Auth**: JWT validated on upgrade. Connection rejected with `4401` if invalid.
- **Reconnection**: Client implements exponential backoff (1s, 2s, 4s, 8s, max 30s). Server sends a monotonically increasing `seq` number with each event; client includes `lastSeq` on reconnect to resume missed events.

### Event Types

| Event | Direction | Payload | Description |
|-------|-----------|---------|-------------|
| `generation:status` | Server → Client | `{ seq, storyId, sceneIndex, stage, status, progress? }` | Per-scene stage progress |
| `scene:preview` | Server → Client | `{ seq, storyId, sceneIndex, thumbnailUrl, videoUrl }` | Scene generation complete, ready for preview in Scene Studio |
| `scene:complete` | Server → Client | `{ seq, storyId, sceneIndex }` | Scene generation complete (all stages finished successfully) |
| `story:complete` | Server → Client | `{ seq, storyId, totalScenes, totalCredits }` | All scenes generated — story ready for Merge/Preview/Export |
| `generation:error` | Server → Client | `{ seq, storyId, sceneIndex, stage, error, retryable }` | Generation failure with retry guidance |
| `credit:update` | Server → Client | `{ seq, balance, consumed }` | Credit balance change |
| `heartbeat` | Bidirectional | `{ seq, ts }` | Keep-alive every 30s |

---

## Push Notifications

Dramatix uses Firebase Cloud Messaging (FCM) for push notifications on both iOS and Android, triggered by backend events:

| Trigger | Notification | Recipient |
|---------|-------------|-----------|
| Generation complete (`story:complete`) | "Your story is ready — watch your characters perform." | Story owner |
| Scene ready for review (`scene:preview`) | "Scene X is ready for review." | Story owner / collaborators |
| Credit balance low (<10 credits) | "Top up your credits to keep directing." | User |
| Team invite received | "[Name] invited you to collaborate on Dramatix." | Invited user |
| Export complete | "Your video is ready to download and share." | Story owner |
| Subscription renewal / payment failure | "Your subscription renews soon." / "Payment failed — update your method." | Subscriber |

**Implementation**: Backend services publish to an FCM topic per user (`user:{user_id}`). The Flutter app subscribes on sign-in. Notification preferences are respected per user settings (see [Screens](screens.md#21-settings)).

---

## Security Architecture

### Authentication & Authorization
- **Firebase Auth** issues JWTs with custom claims for tier (free/creator/pro) and roles (owner/editor/viewer).
- **API Gateway** validates JWTs on every request. FastAPI also validates via `firebase-admin` SDK middleware.
- **Service-to-service**: Internal Lambdas use IAM roles — no shared secrets.
- **WebSocket auth**: Connection authenticated at upgrade via query-param JWT.

### Data Protection
- **Encryption at rest**: RDS (AWS KMS), R2 (server-side encryption), Redis (ElastiCache encryption at rest).
- **Encryption in transit**: TLS 1.3 for all connections. Model provider API calls enforced over HTTPS.
- **Secrets management**: Model provider API keys in AWS Secrets Manager. Firebase credentials in Parameter Store.
- **PII minimization**: Only email and display name as PII. Generated content not mined for ads.

### GDPR / CCPA Compliance
- Data stored in `eu-central-1` for European users (configurable per region).
- Right to access: Export all user data as structured JSON via self-serve dashboard.
- Right to deletion: Hard-delete user, stories, characters, and all generated assets from PostgreSQL + R2 within 30 days.
- Auto-deletion: Free tier content inactive for 90+ days is soft-deleted.

---

## Content Moderation Pipeline

```mermaid
flowchart TD
    INPUT["User submits story/dialogue"] --> TEXT_FILTER["Input Text Filter<br/>Regex + ML classifier"]
    TEXT_FILTER -->|Blocked: hate speech,<br/>harassment, explicit violence| REJECT["Reject with explanation"]
    TEXT_FILTER -->|Flagged: ambiguous content| HUMAN_QUEUE["Human review queue<br/>(moderation team)"]
    TEXT_FILTER -->|Clean| GENERATE["Proceed to generation"]
    HUMAN_QUEUE -->|Rejected| REJECT
    HUMAN_QUEUE -->|Approved| GENERATE
    GENERATE --> OUTPUT_SCAN["Output Content Scan<br/>Visual + audio analysis"]
    OUTPUT_SCAN -->|Blocked: CSAM,<br/>explicit violence| TAKEDOWN["Immediate takedown<br/>+ account review"]
    OUTPUT_SCAN -->|Flagged| HUMAN_QUEUE
    OUTPUT_SCAN -->|Clean| DELIVER["Deliver to user"]
```

---

## Scalability Targets

| Metric | Target | Strategy |
|--------|--------|----------|
| **Stage 1 (scene image)** | 2-5 seconds | Lightweight image model; cache similar prompts |
| **Stage 2 (video)** | 15-45 seconds | Model-dependent; async generation via SQS + worker Lambda |
| **Total per segment** | 20-50 seconds | Sequential stage execution; pre-generate scene images |
| **DB Connections** | Lambda-safe | RDS Proxy pools connections; `asyncpg` pool per Lambda |
| **Parallelization** | Future | Scene images for N+1, N+2 pre-generate while N renders |
| **Cost per segment** | Model-dependent | Stage 1: ~$0.01-0.05; Stage 2: ~$0.10-1.00 |

---

## Related Documents

- [README](README.md): Product concept, SWOT, target audience
- [Schema](schema.md): JSON Schema 2020-12 data model, entity definitions, relationships
- [Features](features.md): Core and advanced feature specifications
- [User Flow](user_flow.md): End-to-end user journey
- [Screens](screens.md): Complete screen inventory and UI specifications
- [Roadmap](roadmap.md): Phased development plan
- [Risk Log](risk_log.md): Centralized risk register with mitigations
- [Monetization](monetization.md): Credit-based pricing model
- [Branding](branding.md): Product voice, visual direction, color palette
- [User Personas](user_personas.md): Target audience profiles
