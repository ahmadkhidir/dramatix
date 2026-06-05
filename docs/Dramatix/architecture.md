# Dramatix Technical Architecture

## Purpose
This document describes the technical architecture for Dramatix — how the platform orchestrates two-stage video generation (scene image → video), manages multi-character continuity, abstracts underlying AI models, and delivers dialogue-driven video stories.

## System Overview
Dramatix is a **two-stage generation platform** with a Flutter mobile frontend (responsive web app in a later phase — see [Roadmap](roadmap.md)) that:
- Builds structured prompts from user-defined characters, dialogue, and scene context
- Generates a scene image that anchors the full visual context (all characters + setting)
- Feeds that scene image + priority character references into a unified video model
- Manages character continuity across segments through a chain of scene images and attribute state
- Abstracts underlying AI providers (Kling, Veo, etc.) behind user-friendly model labels

```mermaid
graph TD
    subgraph User["User Layer (Flutter Mobile)"]
        INPUT["Story Input<br/>Premise, Characters, Dialogue"]
        PREVIEW["Preview & Edit"]
        EXPORT["Export & Share"]
    end

    subgraph Core["Dramatix Core"]
        PLANNER["Scene Planner"]
        PROMPT["Structured Prompt Builder"]
        CONTINUITY["Continuity State Manager"]
        REF_MGR["Reference Image Manager"]
    end

    subgraph Generation["Two-Stage Generation"]
        STAGE1["Stage 1: Scene Image Gen<br/>(Image Model)"]
        STAGE2["Stage 2: Video Gen<br/>(Video Model)"]
        VALIDATOR["Quality Validator"]
    end

    subgraph Abstraction["Model Abstraction Layer"]
        ROUTER["Model Router"]
        ADAPTER_A["Adapter: Spotlight"]
        ADAPTER_B["Adapter: Limelight"]
        ADAPTER_N["Adapter: Model N"]
    end

    INPUT --> PLANNER
    PLANNER --> PROMPT
    CONTINUITY --> PROMPT
    REF_MGR --> PROMPT
    PROMPT --> STAGE1
    STAGE1 --> STAGE2
    STAGE1 --> REF_MGR
    STAGE2 --> VALIDATOR
    VALIDATOR -->|Pass| PREVIEW
    VALIDATOR -->|Fail| PROMPT
    STAGE1 --> ROUTER
    STAGE2 --> ROUTER
    ROUTER --> ADAPTER_A
    ROUTER --> ADAPTER_B
    ROUTER --> ADAPTER_N
    PREVIEW --> EXPORT
    PREVIEW --> CONTINUITY
```

## Core Components

### 1. Input & Creative Intent Layer
- Flutter mobile app accepting user inputs: story premise, genre, audience, and scene-level dialogue scripts.
- Character creation wizard: visual attributes, voice profiles, personality traits, reference images.
- Supports optional inputs: desired video length, scene count, pacing preferences, dialogue style (banter, dramatic, comedic, etc.).
- Converts all inputs into a structured creative brief consumed by the Scene Planner.

### 2. Character & Cast Management
- **Character Profiles**: Store per-character data — visual attributes (appearance, reference images), voice attributes (tone, accent, pitch, pace), personality traits (temperament, mannerisms, speech patterns), and relationship maps (connections to other characters).
- **Cast Library**: Users save character profiles as reusable "cast members" across stories. Auto-casting suggests compatible characters from the library based on story context.
- **Reference Image Store**: Each character has 1-3 canonical reference images used across all generations to maintain visual consistency.

### 3. Scene Planning & Segmentation Engine
- Breaks the story into discrete scenes/segments based on location changes, character entrances/exits, and dialogue beats.
- Produces a scene plan with: scene index, setting description, characters present, primary speaker, primary listener, dialogue summary, emotional tone, and transition cues.
- Generates the **continuity context payload** — the structured object passed to every generation call (see Continuity State Manager below).

### 4. Structured Prompt Builder
The heart of Dramatix's consistency strategy. Constructs generation prompts by assembling:

| Input Source | What It Contributes |
|-------------|-------------------|
| **Scene Plan** | Setting description, mood, actions, characters present |
| **Character Profiles** | Visual appearance, voice attributes, personality, mannerisms |
| **Dialogue Script** | Exact lines, speaker tags, emotional annotations per line |
| **Continuity State** | Previous scene summary, emotional state, last action, next scene hint |
| **Reference Images** | Scene image (from previous segment or newly generated), up to 2 character refs |
| **Model Adapter** | Model-specific prompt formatting, parameter constraints, style tokens |

The Prompt Builder outputs two structured prompts per segment:
1. **Stage 1 Prompt**: Optimized for scene image generation — focuses on spatial layout, lighting, all characters present, setting detail.
2. **Stage 2 Prompt**: Optimized for video generation — includes the generated scene image as reference, focuses on character animation, dialogue delivery, lip-sync, and emotional performance.

### 5. Continuity State Manager
Maintains persistent story state across segments:

```mermaid
stateDiagram-v2
    [*] --> SegmentGenerated
    SegmentGenerated --> StateUpdated: Save scene image + metadata
    StateUpdated --> NextSegmentQueued: Build continuity context
    NextSegmentQueued --> SegmentGenerated: Generate with context
    SegmentGenerated --> UserEdited: User modifies segment
    UserEdited --> StateUpdated: Re-save altered state
    StateUpdated --> DownstreamRegenerated: Rebuild affected segments
    DownstreamRegenerated --> StateUpdated
```

- **Character State**: Tracks each character's emotional state, physical position, last action, and relationship status per segment.
- **Scene Image Chain**: Stores the scene image from each segment — used as "previous scene" context for the next segment's Stage 1 generation.
- **Emotional Arc**: Maps intended emotional trajectory and validates that generated segments follow it.
- **Edit Propagation**: When a user modifies an earlier segment, downstream segments are flagged for regeneration with updated context.

**Continuity Context Payload** — each generation call receives a structured context object:

```json
{
  "segment": {
    "index": 3,
    "total": 8
  },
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
    "setting": "Dimly lit bar, evening",
    "characters_present": ["John", "Mike", "Bartender (background)"],
    "primary_speaker": "John",
    "primary_listener": "Mike",
    "dialogue_preview": "John vents about the argument"
  }
}
```

### 6. Reference Image Manager
Dynamically selects which reference images to include in each generation call, respecting the 3-reference limit:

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

- **Priority Logic**: Primary speaker always gets a reference slot. Secondary slot goes to the character being addressed. Non-priority characters appear in the scene image.
- **Swap Detection**: When the speaker changes between segments, the Reference Image Manager swaps character refs accordingly.
- **Fallback**: If a character has no saved reference image, the system generates one on first use from the character profile description.

**Reference Selection Logic (3+ Characters)** — when a scene has more than 3 characters, the system selects 2 priority reference images:

| Priority | Reference Slot | Selection Rule |
|----------|---------------|----------------|
| **1st** | Character A | The character currently **speaking** or performing the primary action |
| **2nd** | Character B | The character being **spoken to**, reacting, or interacting with Character A |

Non-referenced characters still appear in the scene image — the video model sees them, just doesn't prioritize their animation. When the focus shifts in the next segment (a different character speaks), the reference images swap accordingly.

### 7. Model Abstraction & Routing Layer
Hides underlying AI providers behind user-friendly labels:

```mermaid
graph TD
    USER["User selects:<br/>Spotlight / Limelight / Premiere"]
    ROUTER["Model Router"]
    
    USER --> ROUTER
    ROUTER -->|"Spotlight<br/>Balanced quality & speed"| ADAPTER_A["Kling Adapter"]
    ROUTER -->|"Limelight<br/>Best expressive faces"| ADAPTER_B["Veo Adapter"]
    ROUTER -->|"Premiere<br/>Best cinematic quality"| ADAPTER_C["Sora Adapter"]
    
    ADAPTER_A --> API_A["Kling API"]
    ADAPTER_B --> API_B["Veo API"]
    ADAPTER_C --> API_C["Sora API"]
```

- **Adapter Pattern**: Each provider has a dedicated adapter that translates Dramatix's structured prompt format into the provider's native API format.
- **Capability Descriptors**: Models are described by strengths, not vendors — "Balanced quality and speed," "Best for expressive faces," "Best cinematic quality."
- **Auto-Routing**: The system can recommend or auto-select a model based on scene requirements (emotional close-up → Limelight, wide action shot → Premiere, fast-paced dialogue → Spotlight).
- **Provider Independence**: Switching a model's underlying provider (e.g., moving Spotlight from Kling to a newer provider) requires only an adapter update — no user-facing changes.

### 8. Two-Stage Generation Pipeline

**Why Two-Stage?** Current video generation models impose a hard limit of ~3 reference images per call. In a dialogue-driven story with 3+ characters, passing individual character references quickly hits this ceiling. The two-stage approach solves this by collapsing background + all characters into one scene image (Stage 1), then guiding video generation (Stage 2) with that scene image + up to 2 priority character references — always within the 3-ref limit.

#### Stage 1: Scene Image Generation
- Receives the Stage 1 prompt from the Structured Prompt Builder.
- Routes through the Model Abstraction Layer to the selected image model.
- Generates a single scene frame capturing: all characters present, setting, lighting, spatial layout, and mood.
- Output: Scene image (PNG/JPEG) stored in the Asset Store, fed to Stage 2 and the Reference Image Manager.

#### Stage 2: Unified Video Generation
- Receives: Stage 2 prompt + generated scene image + up to 2 character reference images.
- Routes through the Model Abstraction Layer to the selected video model.
- Generates a complete video segment with: character animation, synchronized dialogue audio, lip-sync, emotional expressions, and scene transitions.
- Output: Video segment (MP4) stored in the Asset Store.

#### End-to-End Generation Flow

```mermaid
flowchart TD
    A["User submits story:<br/>premise + characters + scenes"] --> B["Dramatix plans<br/>segment sequence"]
    B --> C{"Segment index = 1?<br/>(first segment)"}

    C -->|Yes| D["Stage 1: Generate scene image<br/>from character refs + description<br/>(no previous scene)"]
    C -->|No| E["Stage 1: Generate scene image<br/>from previous scene image +<br/>char refs + context"]

    D --> F["Stage 2: Generate video<br/>from scene image + char refs<br/>+ dialogue + context"]
    E --> F

    F --> G{"Quality check:<br/>acceptable?"}

    G -->|No| H{"Retry count<br/>< threshold?"}
    H -->|Yes| I["Adjust prompt params<br/>+ regenerate"]
    I --> C
    H -->|No| J["Flag for user review"]

    G -->|Yes| K{"More segments?"}
    K -->|Yes| L["Save scene image as<br/>'previous' for next segment"]
    L --> C
    K -->|No| M["Assemble final story<br/>concatenate segments"]

    M --> N["Deliver to user"]
```

#### Edge Cases & Handling

| Scenario | Strategy |
|----------|----------|
| **Establishing shot (0 characters)** | Stage 1 generates scene image only. Stage 2 uses scene image + 0 character refs — pure environmental video. |
| **Solo monologue (1 character)** | Stage 1: previous scene + 1 character ref → scene image. Stage 2: scene image + 1 character ref → video. |
| **Dialogue (2 characters)** | Full pipeline with both character refs. Most common case. |
| **Group scene (3+ characters)** | Scene image contains all characters. Video model receives only the 2 priority refs. Non-focus characters animate at lower fidelity from the scene image alone. |
| **Character introduction (first appearance)** | Character ref passed alone for the first time — no "previous scene" inertia to overcome. Scene image anchors them in the new context. |
| **Scene transition (location change)** | Previous scene image still provides character visual anchoring; new setting described in the scene prompt overrides background. The character refs ensure faces/bodies carry forward. |
| **Emotional shift (same location)** | Emotional context in the payload cues Stage 1 to adjust lighting/mood in the scene image; Stage 2 picks up the shift for performance. |

### 9. Quality Validator & Retry Controller
- **Quality Checks**: Evaluates generated output for character consistency (does Character A look like Character A?), dialogue alignment (does the audio match the script?), and scene coherence (does the setting match the description?).
- **Stage-Isolated Retries**:
  - Stage 1 failure → regenerate only the scene image (cheap, fast)
  - Stage 2 failure → regenerate only the video (scene image is already good)
- **Retry Budget**: Per-segment retry limit (e.g., 3 attempts) before flagging for user review.
- **Prompt Refinement**: On retry, the Prompt Builder can adjust parameters (stronger reference weighting, simplified scene description, adjusted pacing) based on the failure mode.

### 10. User Interaction Layer (Flutter Mobile)
- **Preview Player**: Watch generated segments immediately with playback controls (play, pause, scrub). Native video player optimized for mobile.
- **Segment Editor**: Modify dialogue lines, swap character references, adjust scene settings, or regenerate individual segments.
- **Scene Reordering**: Drag-and-drop to rearrange segments; continuity context auto-updates; downstream segments optionally regenerate.
- **Cast Manager**: Create, edit, and organize character profiles. Upload reference images from camera or gallery. Assign to scenes.
- **Push Notifications**: Generation complete, segment ready for review, export finished.

### 11. Export & Distribution Layer
- **Format Transcoding**: Export in platform-optimized aspect ratios (9:16 vertical, 16:9 horizontal, 1:1 square).
- **Segment Concatenation**: Assemble all segments into a single continuous video with optional transition effects.
- **Subtitle Rendering**: Burn-in subtitles or export SRT files. Auto-generated from dialogue script with manual editing.
- **Direct Publishing**: One-click sharing to connected social media accounts (TikTok, Instagram, YouTube).
- **Download Options**: Full video, individual segments, or audio-only MP3.

## Sequence Diagrams

### Two-Stage Segment Generation
```mermaid
sequenceDiagram
    participant User
    participant UI as Frontend
    participant API as Dramatix API
    participant Planner as Scene Planner
    participant Prompt as Prompt Builder
    participant Continuity as Continuity State
    participant RefMgr as Ref Image Manager
    participant Router as Model Router
    participant ImgAPI as Image Model API
    participant VidAPI as Video Model API
    participant Validator as Quality Validator
    participant Store as Asset Store

    User->>UI: Submit story with characters + dialogue
    UI->>API: Create story request
    API->>Planner: Plan scene sequence
    Planner-->>API: Scene plan + segmentation
    API->>Continuity: Initialize story state

    loop For each segment
        API->>Continuity: Fetch continuity context
        Continuity-->>API: Previous scene + emotional state + next scene hint
        API->>RefMgr: Request reference images
        RefMgr-->>API: Scene image + char refs (0-2)
        API->>Prompt: Build Stage 1 prompt
        Prompt-->>API: Image generation prompt

        API->>Router: Route to image model
        Router->>ImgAPI: Generate scene image
        ImgAPI-->>Router: Scene image
        Router-->>API: Scene image

        API->>Prompt: Build Stage 2 prompt (scene image + char refs + dialogue)
        Prompt-->>API: Video generation prompt

        API->>Router: Route to video model
        Router->>VidAPI: Generate video segment
        VidAPI-->>Router: Video segment
        Router-->>API: Video segment

        API->>Validator: Validate quality
        Validator-->>API: Pass / Fail

        alt Pass
            API->>Store: Save scene image + video
            API->>Continuity: Update story state
            API-->>UI: Return segment preview
            UI-->>User: Play segment
        else Fail
            API->>Prompt: Refine prompt (stage-specific retry)
            Note over API,Router: Retry failed stage only
        end
    end

    API-->>UI: All segments complete
    UI-->>User: Story ready for export
```

### Model Abstraction & Routing
```mermaid
sequenceDiagram
    participant Core as Dramatix Core
    participant Router as Model Router
    participant Adapter as Model Adapter
    participant Provider as External AI API
    participant Fallback as Fallback Adapter

    Core->>Router: Generate request<br/>(model: "Spotlight", type: "video")
    Router->>Router: Resolve Spotlight → Provider mapping
    
    alt Primary provider available
        Router->>Adapter: Forward request with adapter config
        Adapter->>Adapter: Translate to provider-native format
        Adapter->>Provider: API call
        Provider-->>Adapter: Response
        Adapter->>Adapter: Normalize to Dramatix format
        Adapter-->>Router: Normalized result
    else Primary provider down / rate-limited
        Router->>Fallback: Route to fallback provider
        Fallback->>Provider: API call (alternate)
        Provider-->>Fallback: Response
        Fallback-->>Router: Normalized result
    end

    Router-->>Core: Return result
```

### Continuity Chain Across Segments
```mermaid
sequenceDiagram
    participant Seg1 as Segment N Pipeline
    participant Store as Asset Store
    participant Continuity as Continuity State
    participant Seg2 as Segment N+1 Pipeline

    Seg1->>Store: Save Scene Image N
    Seg1->>Continuity: Save state:<br/>last_speaker, emotional_state, last_action
    Continuity->>Continuity: Build context for Segment N+1

    Note over Seg2: Segment N+1 begins

    Seg2->>Continuity: Request continuity context
    Continuity-->>Seg2: Scene Image N + state<br/>+ next scene hint

    Seg2->>Seg2: Stage 1: Generate Scene Image N+1<br/>(uses Scene Image N as reference)
    Seg2->>Store: Save Scene Image N+1
    Seg2->>Seg2: Stage 2: Generate Video N+1
    Seg2->>Continuity: Save updated state
```

## Data Model Overview

```mermaid
classDiagram
    Story --> Scene
    Story --> Character
    Scene --> Character : characters_present
    Scene --> Segment : generates
    Character --> CharacterRef : reference_images
    Segment --> SceneImage : stage1_output
    Segment --> SegmentVideo : stage2_output
    Segment --> ContinuityState : updates

    class Story {
        +String story_id
        +String premise
        +String genre
        +String audience
        +String dialogue_style
        +String model_selection
        +String status
    }

    class Character {
        +String character_id
        +String name
        +String visual_description
        +String voice_profile
        +String personality
        +String[] relationships
    }

    class Scene {
        +String scene_id
        +Int index
        +String setting
        +String mood
        +String primary_speaker
        +String primary_listener
        +String dialogue_script
        +String[] characters_present
    }

    class Segment {
        +String segment_id
        +String scene_id
        +Int index
        +String stage1_prompt
        +String stage2_prompt
        +String status
        +Int stage1_retry_count
        +Int stage2_retry_count
    }

    class CharacterRef {
        +String ref_id
        +String image_url
        +String character_id
    }

    class SceneImage {
        +String image_id
        +String segment_id
        +String image_url
        +String model_used
    }

    class SegmentVideo {
        +String video_id
        +String segment_id
        +String video_url
        +String model_used
        +Int duration_seconds
    }

    class ContinuityState {
        +String state_id
        +String story_id
        +Int last_segment_index
        +String last_scene_image_url
        +String emotional_state
        +String last_speaker
        +String last_action
        +String next_scene_hint
    }
```

## Technology Stack

| Layer | Choice | Notes |
|-------|--------|-------|
| **Frontend** | Flutter (Dart) | iOS and Android mobile app |
| **Auth** | Firebase Auth | JWT-based; Apple, Google, email sign-in; free tier unlimited users |
| **Backend Runtime** | Node.js (TypeScript) on AWS Lambda | Low cold start; serverless; same language as IaC |
| **API Gateway** | AWS API Gateway | REST + WebSocket for generation progress streaming |
| **Compute** | AWS Lambda | Serverless functions for API, orchestrator, and prompt builder |
| **Job Queue** | AWS SQS | Async generation jobs with dead-letter queue for failed segments |
| **Database** | Amazon DynamoDB | Serverless NoSQL — story state, character profiles, segment metadata |
| **Object Store** | Cloudflare R2 | Scene images, videos, character refs, exports; **zero egress fees** |
| **Cache** | Amazon ElastiCache (Redis) or DynamoDB DAX | Continuity state, prompt templates, model capability metadata |
| **CDN** | Cloudflare (built into R2) | Video delivery and streaming; zero egress |
| **IaC** | SST (TypeScript) | Purpose-built for AWS serverless; live Lambda dev with `sst dev` |
| **CI/CD** | GitHub Actions | Flutter build, SST deploy, branch-based environments |
| **Monitoring** | AWS CloudWatch + Firebase Crashlytics | Lambda logs/metrics + Flutter crash reporting |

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
        APIGW["API Gateway<br/>REST + WebSocket"]
        LAMBDA_HTTP["Lambda<br/>HTTP handlers"]
        LAMBDA_ORCH["Lambda<br/>Orchestrator<br/>Prompt Builder"]
        SQS["SQS<br/>Generation Queue<br/>+ DLQ"]
        DYNAMO["DynamoDB<br/>Stories, Characters,<br/>Scenes, Segments"]
        CACHE["ElastiCache / DAX<br/>Continuity State<br/>Prompt Templates"]
    end

    subgraph Storage["Storage"]
        R2["Cloudflare R2<br/>Videos + Images<br/>Zero egress"]
    end

    subgraph CI["CI/CD"]
        GHA["GitHub Actions"]
        SST["SST Deploy"]
    end

    FLUTTER -->|"JWT"| FIREBASE
    FLUTTER -->|"REST"| APIGW
    FLUTTER -->|"WebSocket"| APIGW
    APIGW -->|"verify JWT"| FIREBASE
    APIGW --> LAMBDA_HTTP
    LAMBDA_HTTP --> DYNAMO
    LAMBDA_HTTP --> SQS
    SQS --> LAMBDA_ORCH
    LAMBDA_ORCH -->|"Stage 1: scene image"| R2
    LAMBDA_ORCH -->|"Stage 2: video"| R2
    LAMBDA_ORCH --> DYNAMO
    LAMBDA_ORCH --> CACHE
    LAMBDA_HTTP --> CACHE
    FLUTTER -->|"stream / download"| R2
    GHA --> SST
    SST --> AWS
```

### Why This Stack?

- **AWS serverless** — no idle compute cost; Lambda free tier covers 1M requests/month; scales to zero during inactivity
- **Firebase Auth** — best Flutter SDK, free for unlimited users, trivial Apple Sign-In for iOS App Store compliance
- **Cloudflare R2** — zero egress fees for video delivery (the biggest hidden cost); S3-compatible API, swap-in for S3 in any SDK
- **SST** — TypeScript IaC built for serverless; `sst dev` gives live Lambda reloading (edit, save, test instantly)
- **DynamoDB** — serverless NoSQL, on-demand capacity, no connection pooling needed from Lambda
- **GitHub Actions** — free for public repos, mature Flutter build + SST deploy actions

## Scalability & Performance

| Metric | Target | Strategy |
|--------|--------|----------|
| **Stage 1 (scene image)** | 2-5 seconds | Lightweight image model; cache similar setting prompts |
| **Stage 2 (video)** | 15-45 seconds | Model-dependent; async generation with progress streaming |
| **Total per segment** | 20-50 seconds | Sequential stage execution; pre-generate scene images for upcoming segments |
| **Parallelization** | Future | Scene images for segments N+1, N+2 can pre-generate while segment N renders |
| **Cost per segment** | Model-dependent | Stage 1: ~$0.01-0.05; Stage 2: ~$0.10-1.00 (varies by model and duration) |

## Risks & Mitigations

See the centralized [Risk Log](risk_log.md) for the full risk register with severity ratings, ownership, and response playbooks. Key architecture-level risks and their mitigations are summarized below:

| Risk | Risk Log ID | Mitigation |
|------|------------|-----------|
| **Multi-character visual inconsistency** | T-01 | Reference image anchoring + continuity state with visual descriptors; user override capability |
| **Model API changes/deprecation** | T-02 | Adapter pattern isolates provider-specific logic; fallback routing to alternate providers |
| **Scene image quality bottleneck** | T-07 | Retry Stage 1 independently (0.2 credits); allow users to upload custom scene images as override |
| **Generation latency exceeds expectations** | T-05 | Async processing with progress streaming; pre-generation of scene images; model tier selection |
| **Continuity state bloat in long stories** | T-06 | Continuity state summarization after N segments; user-reviewable context summaries |

---

## Security Architecture

### Authentication & Authorization
- **Firebase Auth** issues JWTs with custom claims for tier (free/creator/pro) and roles (owner/editor/viewer).
- **API Gateway** validates JWTs on every request via a custom authorizer Lambda.
- **Service-to-service**: Internal Lambdas use IAM roles — no shared secrets.
- **WebSocket auth**: Connection authenticated at upgrade via query-param JWT; token refresh handled client-side.

### Data Protection
- **Encryption at rest**: DynamoDB encrypts all tables by default (AWS KMS). R2 supports server-side encryption. Redis (ElastiCache) uses encryption at rest if enabled.
- **Encryption in transit**: TLS 1.3 for all API Gateway, R2, and WebSocket connections. Model provider API calls enforced over HTTPS.
- **Secrets management**: Model provider API keys stored in AWS Secrets Manager with automatic rotation where supported. Firebase service account credentials in Parameter Store.
- **PII minimization**: Only email and display name stored as PII. Generated content (stories, characters, dialogue) tagged as user-generated, not mined for ads.

### GDPR / CCPA Compliance (Risk L-05)
- Data stored in `eu-central-1` for European users (configurable per region).
- Right to access: Export all user data as structured JSON via self-serve dashboard.
- Right to deletion: Hard-delete user, stories, characters, and all generated assets from DynamoDB + R2 within 30 days.
- Auto-deletion: Free tier content inactive for 90+ days is soft-deleted. Purchased-credit content retained indefinitely unless user deletes.
- Data Processing Agreement (DPA) available for Enterprise customers.

### Children's Privacy (Risk L-04)
- No account creation for users under 13 without verified parental consent (COPPA compliance).
- Child-character generation restricted to cartoon/non-realistic styles.
- Dialogue content moderation is stricter for stories tagged with "kids" audience.

---

## Content Moderation Pipeline (Risk L-07, L-01)

Dramatix's character-driven dialogue creates unique moderation challenges — characters may express harmful sentiments "in character" — requiring context-aware filtering:

```mermaid
flowchart TD
    INPUT["User submits story/dialogue"] --> TEXT_FILTER["Input Text Filter<br/>Regex + ML classifier"]
    TEXT_FILTER -->|Blocked: hate speech,<br/>harassment, explicit violence| REJECT["Reject with explanation"]
    TEXT_FILTER -->|Flagged: ambiguous content| HUMAN_QUEUE["Human review queue<br/>(moderation team)"]
    TEXT_FILTER -->|Clean| GENERATE["Proceed to generation"]
    HUMAN_QUEUE -->|Rejected| REJECT
    HUMAN_QUEUE -->|Approved| GENERATE
    
    GENERATE --> OUTPUT_SCAN["Output Content Scan<br/>Visual + audio analysis"]
    OUTPUT_SCAN -->|Blocked: CSAM<br/>(child sexual abuse<br/>material), explicit<br/>violence, gore| TAKEDOWN["Immediate takedown<br/>+ account review"]
    OUTPUT_SCAN -->|Flagged| HUMAN_QUEUE
    OUTPUT_SCAN -->|Clean| DELIVER["Deliver to user"]
```

### Key Design Decisions
- **Input filtering**: Proactive regex + ML classifier on dialogue text and character descriptions before generation. Blocks hate speech, harassment, explicit sexual violence, and CSAM-related terms (child sexual abuse material). This is the cheapest and most effective layer.
- **Output scanning**: Post-generation scan of video/audio for policy violations. More expensive, run on a sample basis initially, expanding to 100% as scale justifies.
- **Context-aware moderation**: Distinguishes fictional villain dialogue ("I'll destroy you!") from targeted harassment ("I'll find you at [address]"). Uses character context (story audience, genre tags) as signals.
- **User reporting**: In-app reporting with reason categories. Reported content enters a priority human review queue.
- **Celebrity/IP likeness detection** (Risk L-02): Input filtering for known celebrity names and trademarked character names. Future: visual similarity scanning against a reference database.
- **Watermark traceability**: All free-tier exports include a Dramatix watermark for origin tracing. Paid-tier exports include invisible forensic watermarking for content provenance.

---

## WebSocket Protocol: Generation Progress Streaming

Used to stream generation status updates to the Flutter client without polling.

### Connection
- **Endpoint**: `wss://api.dramatix.com/ws?token=<JWT>`
- **Auth**: JWT validated on upgrade. Connection rejected with `4401` if invalid.
- **Reconnection**: Client implements exponential backoff (1s, 2s, 4s, 8s, max 30s). Server sends a monotonically increasing `seq` number with each event; client includes `lastSeq` on reconnect to resume missed events.

### Event Types

| Event | Direction | Payload | Description |
|-------|-----------|---------|-------------|
| `generation:status` | Server → Client | `{ seq, storyId, segmentIndex, stage, status, progress? }` | Per-segment stage progress (pending → stage1_running → stage1_complete → stage2_running → complete) |
| `segment:preview` | Server → Client | `{ seq, storyId, segmentIndex, thumbnailUrl, videoUrl }` | Segment ready for review |
| `story:complete` | Server → Client | `{ seq, storyId, totalSegments, totalCredits }` | All segments generated |
| `generation:error` | Server → Client | `{ seq, storyId, segmentIndex, stage, error, retryable }` | Generation failure with retry guidance |
| `credit:update` | Server → Client | `{ seq, balance, consumed }` | Credit balance change after generation |
| `heartbeat` | Bidirectional | `{ seq, ts }` | Keep-alive every 30s |

---

## CI/CD Pipeline

```mermaid
flowchart LR
    PR["Pull Request"] --> LINT["Lint + Static Analysis<br/>dart analyze, eslint"]
    LINT --> TEST["Unit + Widget Tests<br/>flutter test, jest"]
    TEST --> BUILD["Preview Build<br/>flutter build (debug)"]
    
    MAIN["Merge to main"] --> STAGE["Deploy to Staging<br/>sst deploy --stage staging"]
    STAGE --> E2E["E2E Smoke Tests"]
    E2E -->|Pass| PROD["Deploy to Production<br/>sst deploy --stage production"]
    E2E -->|Fail| ROLLBACK["Rollback staging"]
```

### Pipeline Details
- **CI**: GitHub Actions. Matrix build for Flutter (iOS + Android) and TypeScript (Lambdas + SST).
- **CD**: SST handles Lambda deployments with canary traffic shifting. CloudFront invalidation on Flutter web deploy.
- **Branch strategy**: `main` = production-ready. Feature branches deploy ephemeral environments (`sst deploy --stage feat-<name>`) for integration testing.
- **Secrets**: Model provider keys injected at deploy time via GitHub Actions secrets → SST `.env` → AWS Secrets Manager.
- **Rollback**: `sst deploy` supports rollback to previous CloudFormation stack version. R2 assets are immutable (versioned); DB rollback requires point-in-time recovery on DynamoDB.

---

## Environments

| Environment | Purpose | Database | Model Providers | Access |
|-------------|---------|----------|----------------|--------|
| **Development** (`dev`) | Local + ephemeral feature branches | DynamoDB local / dev table | Provider sandboxes with mock fallback | Dev team only |
| **Staging** (`staging`) | Integration testing, beta previews | DynamoDB staging table (separate AWS account) | Provider sandboxes, rate-limited | Beta users + internal |
| **Production** (`production`) | Live user traffic | DynamoDB production table | Live provider APIs with fallback routing | All users |

- **Data isolation**: No production data in staging. Beta testers use staging with generated/placeholder data.
- **Feature flags**: LaunchDarkly or custom DynamoDB-based flag system for gradual rollouts and A/B tests.

---

## Rate Limiting & Abuse Prevention

| Layer | Strategy | Details |
|-------|----------|---------|
| **API Gateway** | Token bucket per user | 60 req/min for authenticated users, 10 req/min for unauthenticated. 429 responses with `Retry-After` header. |
| **Generation Queue** | Priority lanes | Paid users get priority queue placement. Free tier uses lowest-priority lane. Per-user concurrent generation cap (2 for free, 5 for paid). |
| **Credit Abuse** | Multi-account detection | Referral program ("give 5, get 5") monitored for systematic abuse. Device fingerprinting + email domain analysis. Free credits limited to 1 account per device. |
| **Model Provider** | Provider-level rate limits | Each provider adapter tracks rate limits independently. Pre-flight checks before queuing jobs. Automatic backpressure when approaching limits. |
| **Content Moderation** | Input velocity monitoring | Rapid-fire story submissions from a single account trigger cooldown. Bulk creation patterns flagged for review. |

---

## Observability & Monitoring

| Signal | Tool | What's Tracked |
|--------|------|---------------|
| **Logs** | AWS CloudWatch | Lambda invocations, API Gateway access logs, generation job lifecycle |
| **Metrics** | CloudWatch Metrics + custom | Generation latency (Stage 1 + Stage 2), retry rates, credit consumption rate, API error rates |
| **Traces** | AWS X-Ray | End-to-end segment generation trace across Lambda → SQS → Orchestrator → Model APIs |
| **Crash Reporting** | Firebase Crashlytics | Flutter app crashes, ANRs, non-fatals |
| **Analytics** | Firebase Analytics / PostHog | User acquisition funnel, feature adoption, free-to-paid conversion, persona segmentation |
| **Alerts** | CloudWatch Alarms → PagerDuty | Model provider downtime (T-02), cost-per-segment spike (B-02), generation failure rate > 20%, credit fraud velocity |

### Key Metrics for Dashboards
- **Business**: DAU/MAU, free-to-paid conversion %, avg revenue per paying user, credit consumption rate
- **Product**: Stories created/day, avg scenes/story, model selection distribution, regeneration rate
- **Engineering**: p50/p95 generation latency per model, API error rate, queue depth, cost per segment

---

## Testing Strategy

| Layer | Scope | Tools | Target |
|-------|-------|-------|--------|
| **Unit** | Prompt Builder logic, ContinuityState management, Reference Image Manager selection rules, credit calculation | `flutter test`, `jest` | >80% coverage on core business logic |
| **Widget** | Flutter UI components (character creation wizard, dialogue editor, preview player) | `flutter test` (WidgetTester) | All user-facing widgets |
| **Integration** | End-to-end generation pipeline (mock model APIs), credit purchase flow, export pipeline | `integration_test` (Flutter), `jest` | Critical user journeys |
| **API Contract** | OpenAPI spec validation for REST endpoints, JSON Schema validation for WebSocket events | `jest` + spec validators | All endpoints |
| **Performance** | Generation latency benchmarks, concurrent user load testing | `k6` or `artillery` | 50 concurrent generation jobs |
| **Accessibility** | Flutter accessibility scanner, Lighthouse for web | `flutter test` (a11y), Lighthouse CI | WCAG 2.1 AA |

---

## Accessibility Guidelines

- **Flutter App**: Semantic labels on all interactive elements. Screen reader support (TalkBack/VoiceOver). Sufficient color contrast (WCAG AA, 4.5:1 minimum). Keyboard navigation for web.
- **Generated Videos**: Auto-generated subtitles (SRT + burn-in). Option for closed captions with speaker labels. Audio descriptions for key visual actions (future).
- **Color Palette Compliance**: All branding colors verified against WCAG AA contrast ratios. See [Branding](branding.md) for palette.
- **Testing**: Accessibility audit at each milestone. Flutter accessibility scanner in CI. Manual screen reader testing before launch.

---
