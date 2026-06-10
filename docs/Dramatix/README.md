# Dramatix

## Product Concept
Dramatix is an AI-powered video story generation platform where **characters tell the story through dialogue** — no narrator, just characters speaking, reacting, and performing. Accessed via a Flutter mobile app (with a responsive web app planned for a later phase), Dramatix produces fully voiced, animated video scenes where every character has a distinct voice, personality, and on-screen presence.

Users provide a story premise, define characters (or let the system generate them), and Dramatix produces a complete dialogue-driven video story through a **two-stage pipeline**: first generating a scene image that anchors the full visual context, then producing animated video with synchronized character dialogue in a single video generation pass.

### What Makes Dramatix Different
Dramatix is not a narrated story generator or a general-purpose text-to-video tool. It is purpose-built for dialogue-driven character performance:

| Aspect | Traditional Story Tools | Dramatix |
|--------|------------------------|----------|
| **Storytelling Mode** | Narrator-driven (third-person narration) | Character-driven (dialogue-only scenes) |
| **Generation Approach** | Modular pipeline — separate models for images, audio, and syncing | Two-stage pipeline — scene image generation + unified video generation in one pass |
| **Output Format** | Cinematic stills + voice narration (video as add-on) | Full video with character animation and dialogue from day one |
| **Voice Handling** | Single narrator voice per story | Multiple distinct character voices per scene |
| **Creative Control** | Direct the narrative arc and visual style | Direct character interactions, dialogue flow, and scene dynamics |

### Core Capabilities
- **Two Creation Paths**: Choose between **Guided Wizard** (step-by-step premise → cast → relationships → scenes → media) or **AI Batch Generation** (free-form story description → AI-parsed structure → review and refine). Both paths converge at manual media generation per scene.
- **Dialogue-Driven Storytelling**: Stories unfold entirely through character conversations, reactions, and interactions — like watching a play or an animated scene.
- **Two-Stage Video Generation**: Scene image generation establishes full visual context (all characters, setting, layout), then a unified video model produces synchronized video, audio, and character performance — all within real model constraints (max 3 reference images).
- **Multi-Character Performance**: Each character maintains a consistent voice, personality, and visual appearance across all scenes, with dynamic emotional range. Directed relationships between characters feed into the continuity engine for richer dynamics.
- **Natural Scene Flow**: Characters enter, exit, interact, and react organically — the story feels like a performed drama rather than a read narration.

## Target Audience
- **Social Media Content Creators**: Produce character-driven short-form videos for TikTok, Instagram Reels, and YouTube Shorts — dialogue scenes that feel like clips from a show.
- **Parents & Families**: Create personalized stories where family members become characters, acting out adventures together.
- **Educators**: Generate dialogue-based learning scenarios — historical figures debating, scientists explaining concepts to each other, or language-learning roleplays.
- **Marketing & Advertising**: Create story-driven ads with characters that sell through conversation and demonstration rather than narration.
- **Independent Storytellers & Writers**: Bring scripts and character ideas to life as performed scenes, prototyping dialogue before committing to full production.
- **Indie Game & Visual Novel Developers**: Generate voiced character dialogue scenes, consistent character portraits, and voice performances for narrative games — bypassing the cost and time of hiring voice actors and artists.

## SWOT Analysis

### Strengths
- **Two-Stage Simplicity**: Scene image + unified video generation in a clean pipeline — simpler orchestration than traditional multi-model approaches while working within real model constraints.
- **Native Video Output**: Full animated video with character performance from day one — no "stills only" MVP phase, making it immediately compelling for social media.
- **Dialogue-Driven Engagement**: Character conversations are inherently more dynamic and watchable than narrated stories — they feel like scenes from a movie/show rather than an audiobook with pictures.
- **Multi-Voice Immersion**: Distinct voices per character create a richer, more immersive experience than a single narrator voice.
- **Broader Platform Appeal**: Video-first output aligns perfectly with TikTok, Reels, Shorts — platforms that reward short, character-driven, dialogue-heavy content.

### Weaknesses
- **Prompt Engineering Complexity**: The structured prompt system needed for consistent multi-character video — incorporating voice attributes, visual references, scene transitions, and pacing — is inherently complex. Dramatix handles this complexity internally; users provide character profiles and dialogue without ever seeing the prompt layer.
- **Quality Ceiling of Current Tech**: Unified video generation models are still maturing. Multi-character consistency, precise lip-sync, and long-scene coherence remain challenging regardless of prompt quality.
- **Higher Compute Cost Per Output**: Full video generation with character animation is significantly more expensive than still-image approaches, impacting scalability, free-tier viability, and margin.
- **Multi-Character Consistency Risk**: Even with reference images and structured prompts, keeping multiple characters visually and behaviorally consistent across scenes is a hard, unsolved problem in current models.
- **Retry Cost Amplification**: A bad video output means regenerating the full segment (Stage 2). However, the scene image (Stage 1) can be independently regenerated if it's the source of the issue, preventing unnecessary rework.

### Opportunities
- **Short-Form Video Boom**: Platforms like TikTok, Reels, and Shorts are hungry for character-driven, dialogue-heavy content. Dramatix can position as the go-to tool for creating "clip from a show" style videos — a format that outperforms narrated content.
- **Multi-Language Character Dubbing**: Since characters speak directly, Dramatix could offer instant localization — generate the same scene with characters speaking different languages, opening global markets with minimal effort.
- **Interactive / Branching Dialogue**: A natural evolution is letting viewers or creators choose dialogue paths, enabling "choose-your-own-adventure" video stories or interactive ads.
- **IP & Character Franchising**: Creators could build recurring character "casts" — consistent personas they reuse across stories, building audience attachment and opening merchandising/spin-off potential.
- **First-Mover in Dialogue-Only Video Generation**: While many tools generate narrated content or talking-head videos, few focus specifically on multi-character dialogue scenes — a differentiated niche with less competition.

### Threats
- **Big Tech Entry**: OpenAI (Sora), Google (Veo, Gemini), Meta, and others are rapidly advancing video generation. They could add multi-character dialogue features to their platforms, absorbing Dramatix's niche.
- **Model Deprecation Risk**: Dramatix abstracts the underlying model from users — but if a key provider like Kling, Gemini, or Veo changes pricing, deprecates an API, or restricts usage, it could break the product experience.
- **Content Moderation Complexity**: Character dialogue introduces new moderation challenges — characters could be prompted to say harmful things, requiring robust input/output filtering beyond what simple narration needs.
- **Copyright & Likeness Issues**: Users may try to generate characters resembling celebrities or IP-protected figures. Legal exposure is higher with visual character performance than with narrated audio.
- **Adoption Friction**: Users familiar with simple text-to-video tools may find Dramatix's structured prompt system (character attributes, scene references, transition context) too complex, limiting mainstream adoption.

## Technology Stack

| Layer | Choice | Notes |
|-------|--------|-------|
| **Frontend** | Flutter (Dart) | iOS and Android mobile app |
| **Auth** | Firebase Auth | JWT-based; Apple, Google, email sign-in |
| **Backend Runtime** | Python 3.12 + FastAPI + Mangum | Modular service classes; Mangum adapts for AWS Lambda |
| **API Versioning** | URL prefix `/api/v1/` | All endpoints versioned from day one |
| **Compute** | AWS Lambda (Python 3.12) | Serverless; API + worker functions |
| **Database** | PostgreSQL (Amazon RDS / Aurora) | Relational schema; Alembic migrations; full local parity |
| **ORM** | SQLModel (SQLAlchemy + Pydantic) | Single class = DB table + API schema — no duplication |
| **Cache** | Amazon ElastiCache (Redis) | Continuity state |
| **Job Queue** | AWS SQS (+ Celery for local dev) | Async generation jobs with dead-letter queue |
| **Storage & CDN** | Cloudflare R2 (zero egress) | S3-compatible; MinIO for local development |
| **IaC** | Terraform (HCL) | Modular AWS provisioning; S3 backend + DynamoDB lock |
| **CI/CD** | GitHub Actions | Flutter build, Python tests + lint, terraform plan/apply |
| **Local Dev** | Docker Compose | Full stack: FastAPI + PostgreSQL + Redis + MinIO |

*Full stack rationale in [Architecture](architecture.md#technology-stack).*

## Documentation Links

### Core Product
- [Features](features.md): Detailed list of core and advanced capabilities.
- [User Personas](user_personas.md): Profiles of target customers and their needs.
- [User Flow](user_flow.md): End-to-end user journey from story creation to export.
- [Screens](screens.md): Complete screen inventory and UI specifications.
- [Architecture](architecture.md): Technical design, service specifications, local development, two-stage pipeline, infrastructure, security, CI/CD, and environments.
- [Schema](schema.md): JSON Schema 2020-12 data model, entity definitions, relationships, and implementation notes.

### Business & Strategy
- [Monetization](monetization.md): Credit-based pricing model, unit economics, and revenue projections.
- [Roadmap](roadmap.md): Phased development plan from MVP to advanced features.

### Risk & Compliance
- [Risk Log](risk_log.md): Centralized risk register with severity ratings, mitigations, and response playbooks.

### Brand & Experience
- [Branding & Style Guidelines](branding.md): Product voice, visual direction, color palette, and brand rules.
