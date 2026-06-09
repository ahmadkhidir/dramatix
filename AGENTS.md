# AGENTS.md — Dramatix

## Source of Truth

`docs/Dramatix/` is the **primary source of truth** for all product requirements, features, user flows, screen designs, data models, architecture, and business logic. This `AGENTS.md` file is a **complementary quick-reference** for development conventions, stack details, and commonly used commands. When in doubt, consult the docs first.

---

## Tech Stack

| Layer | Technology | Version / Notes |
|-------|-----------|-----------------|
| **Frontend** | Flutter (Dart) | iOS + Android mobile app; web app (Phase 3) |
| **Routing** | `go_router` | Declarative routing for Flutter |
| **Auth** | Firebase Auth | JWT-based; Apple, Google, Email sign-in |
| **Backend Runtime** | Python 3.12 + FastAPI + Mangum | Mangum adapts FastAPI for AWS Lambda |
| **API Versioning** | URL prefix `/api/v1/` | All endpoints versioned from day one |
| **Compute** | AWS Lambda (Python 3.12) | Serverless; API + worker functions |
| **Database** | PostgreSQL (Amazon RDS / Aurora) | Relational; Alembic migrations |
| **ORM** | SQLModel (SQLAlchemy + Pydantic) | Single class = DB table + API schema |
| **Cache** | Amazon ElastiCache (Redis) | Continuity state, prompt templates |
| **Job Queue** | AWS SQS (+ Celery for local dev) | Async generation jobs with DLQ |
| **Storage & CDN** | Cloudflare R2 (zero egress) | S3-compatible; MinIO for local dev |
| **IaC** | Terraform (HCL) | Modular AWS provisioning; S3 backend + DynamoDB lock |
| **CI/CD** | GitHub Actions | Flutter build, Python tests + lint, Terraform plan/apply |
| **Local Dev** | Docker Compose | Full stack: FastAPI + PostgreSQL + Redis + MinIO + worker |
| **WebSocket** | AWS API Gateway WebSocket API | Generation progress streaming to Flutter client |
| **Push Notifications** | Firebase Cloud Messaging (FCM) | iOS + Android push notifications |
| **Payments** | Stripe (Checkout + Billing) + IAP | Credit packs + subscriptions |
| **Typography** | Google Fonts (`google_fonts` package) | Playfair Display (headings), Inter (body/UI); no bundled .ttf files |
| **Monitoring** | AWS CloudWatch + Firebase Crashlytics | Lambda logs/metrics + Flutter crash reporting |

---

## Project Structure

```
dramatix/
├── AGENTS.md                  # This file
├── docs/
│   └── Dramatix/              # Product documentation (source of truth)
│       ├── README.md          # Product concept, SWOT, audience, stack table
│       ├── features.md        # Feature catalog (F-001 through F-204)
│       ├── architecture.md    # System design, services, pipeline, infra, security
│       ├── schema.md          # JSON Schema 2020-12 data model + entity definitions
│       ├── screens.md         # Complete screen inventory + shared components
│       ├── user_flow.md       # End-to-end user journeys
│       ├── roadmap.md         # Phased development slices + timelines
│       ├── monetization.md    # Credit system, pricing tiers, unit economics
│       ├── risk_log.md        # Risk register with mitigations
│       ├── branding.md        # Voice, tone, visual style, color palette
│       └── user_personas.md   # Target audience profiles
├── frontend/                  # Flutter mobile app
│   ├── lib/
│   │   ├── main.dart          # App entry point
│   │   ├── app/               # App bootstrap (app.dart, app_router.dart)
│   │   ├── core/              # Shared cross-cutting code
│   │   │   ├── domain/
│   │   │   │   └── entities/  # Shared models: Story, Character, Scene, User
│   │   │   ├── theme/         # Color palette, typography, design tokens
│   │   │   ├── constants/     # App config, env
│   │   │   ├── widgets/       # Shared components (CreditBadge, CharacterCard, DialogueLine, SceneCard, WizardProgress, etc.)
│   │   │   └── network/       # ApiClient (HTTP + JWT)
│   │   ├── features/          # Feature-first modules
│   │   │   ├── auth/          # AuthBloc, SignIn, Splash, Onboarding, AppShell
│   │   │   │   ├── data/
│   │   │   │   │   └── repositories/  # AuthRepository (Firebase wrapper)
│   │   │   │   └── presentation/
│   │   │   │       ├── bloc/          # AuthBloc, AuthEvent, AuthState
│   │   │   │       ├── screens/       # Splash, SignIn, Onboarding, AppShell
│   │   │   │       └── widgets/       # Auth-specific widgets
│   │   │   ├── stories/       # Dashboard, My Stories, Story Detail, New Story
│   │   │   │   ├── data/
│   │   │   │   │   └── repositories/  # StoryRepository
│   │   │   │   └── presentation/
│   │   │   │       ├── bloc/          # (future) StoryBloc
│   │   │   │       ├── screens/       # Dashboard, MyStories, StoryDetail, NewStory
│   │   │   │       └── widgets/       # Story-specific widgets
│   │   │   ├── characters/    # Cast Library, Character Create/Detail
│   │   │   │   ├── data/
│   │   │   │   │   └── repositories/  # CharacterRepository
│   │   │   │   └── presentation/
│   │   │   │       ├── bloc/          # (future) CharacterBloc
│   │   │   │       ├── screens/       # CastLibrary, CharacterCreate, CharacterDetail
│   │   │   │       └── widgets/       # Character-specific widgets
│   │   │   ├── scenes/        # Scene Planner (Outline), Scene Studio
│   │   │   │   ├── data/
│   │   │   │   │   └── repositories/  # SceneRepository
│   │   │   │   └── presentation/
│   │   │   │       ├── bloc/          # (future) SceneBloc
│   │   │   │       ├── screens/       # ScenePlanner, SceneStudio
│   │   │   │       └── widgets/       # Scene-specific widgets
│   │   │   └── profile/       # Profile screen
│   │   │       ├── data/
│   │   │       │   └── repositories/  # UserRepository
│   │   │       └── presentation/
│   │   │           ├── bloc/          # (future) ProfileBloc
│   │   │           ├── screens/       # Profile
│   │   │           └── widgets/       # Profile-specific widgets
│   │   └── l10n/              # Localization (future Phase 3)
│   ├── test/
│   │   ├── unit/
│   │   ├── widget/
│   │   └── integration/
│   └── pubspec.yaml
├── backend/                   # Python / FastAPI
│   ├── app/
│   │   ├── main.py            # FastAPI app factory + Mangum handler
│   │   ├── config.py          # Settings from env vars
│   │   ├── api/
│   │   │   └── v1/            # Versioned API routes
│   │   │       ├── stories.py
│   │   │       ├── characters.py
│   │   │       ├── scenes.py
│   │   │       ├── generation.py
│   │   │       ├── exports.py
│   │   │       └── ws.py      # WebSocket handler
│   │   ├── services/          # Injectable service classes (extend BaseService)
│   │   │   ├── story_service.py
│   │   │   ├── character_service.py
│   │   │   ├── scene_planner.py
│   │   │   ├── prompt_builder.py
│   │   │   ├── continuity_state_manager.py
│   │   │   ├── reference_image_manager.py
│   │   │   ├── model_router.py
│   │   │   ├── quality_validator.py
│   │   │   ├── generation_service.py
│   │   │   └── export_service.py
│   │   ├── adapters/          # AI provider adapters (implement BaseModelAdapter: image, video, text gen)
│   │   │   ├── base.py
│   │   │   ├── kling_adapter.py
│   │   │   ├── veo_adapter.py
│   │   │   ├── sora_adapter.py
│   │   │   └── gemini_adapter.py
│   │   ├── models/            # SQLModel ORM classes (DB table + API schema)
│   │   │   ├── user.py
│   │   │   ├── story.py
│   │   │   ├── character.py
│   │   │   ├── character_ref.py
│   │   │   ├── scene.py
│   │   │   ├── segment.py
│   │   │   ├── scene_image.py
│   │   │   ├── segment_video.py
│   │   │   ├── export.py
│   │   │   ├── generation_job.py
│   │   │   ├── continuity_state.py
│   │   │   ├── model_provider.py
│   │   │   └── credit_transaction.py
│   │   ├── middleware/        # JWT validation, CORS, rate limiting
│   │   ├── dependencies/      # FastAPI dependency injection
│   │   └── worker/            # SQS-triggered Lambda handler
│   │       └── handler.py
│   ├── migrations/            # Alembic migrations
│   ├── tests/
│   ├── alembic.ini
│   ├── requirements.txt
│   └── Dockerfile
├── infra/                     # Terraform (HCL)
│   ├── main.tf
│   ├── variables.tf
│   ├── modules/
│   │   ├── vpc/
│   │   ├── rds/
│   │   ├── lambda/
│   │   ├── sqs/
│   │   ├── elasticache/
│   │   └── api_gateway/
│   └── environments/
│       ├── dev/
│       ├── staging/
│       └── prod/
├── docker-compose.yml         # Local dev: FastAPI + PostgreSQL + Redis + MinIO + worker
└── .github/
    └── workflows/             # CI/CD: Flutter build, Python tests + lint, Terraform plan/apply
```

---

## Coding Style & Conventions

### Python (Backend)
- **Formatter**: Black with line length 100
- **Linter**: Ruff (replaces Flake8, isort, pylint)
- **Type hints**: Required on all function signatures and public methods. Use `mypy` (strict mode) in CI.
- **Docstrings**: Google-style for all public functions, classes, and modules. Include `Args:`, `Returns:`, `Raises:`.
- **Service pattern**: All business logic lives in injectable service classes extending `BaseService`. No logic in route handlers.
- **SQLModel**: A single class serves as DB table, Pydantic validation schema, and OpenAPI contract. Use `table=True` for DB models.
- **API versioning**: All routes under `/api/v1/`. Use `APIRouter(prefix="/api/v1")`.
- **Environment**: 12-factor app. Config via `Pydantic.BaseSettings` from env vars (no hardcoded secrets).
- **Error handling**: Custom exception classes per domain. FastAPI exception handlers map to consistent JSON error responses.

### Dart / Flutter (Frontend)
- **Formatter**: `dart format` (line length 80)
- **Linter**: `flutter_lints` (core set) — extend with `require_trailing_commas`, `prefer_const_constructors`
- **State management**: flutter_bloc (Cubit pattern). One Cubit per feature domain. Cubits extend `Cubit<State>` from `package:flutter_bloc`. States are immutable data classes with `copyWith`. Use `BlocBuilder`/`BlocSelector` for reactive UI, `context.read<Cubit>()` for method calls. DI via `RepositoryProvider` for plain service classes.
- **Widget structure**: One widget per file (with private sub-widgets in the same file when they are only used there).
- **Routing**: `go_router` with typed routes. Route paths mirror screen names (e.g., `/dashboard`, `/story/:id`).
- **Models**: `fromJson`/`toJson` factory constructors. Use `json_serializable` for codegen if model count grows.
- **Typography**: Load fonts via `google_fonts` — never bundle `.ttf` files in `assets/fonts/`. Headings: `GoogleFonts.playfairDisplay()`. Body/UI: `GoogleFonts.inter()`. Dialogue editor text: monospace/serif styling (future Phase 1 slice).
- **Theme**: Use `ThemeData` with the color palette from [Branding](docs/Dramatix/branding.md#color-palette). Tokens: `DramaticCrimson`, `StageGold`, `BackstageBlack`, `ScriptWhite`, `SceneGray`.
- **Widget naming**: Match the shared component names in [Screens](docs/Dramatix/screens.md#shared-components) (e.g., `CreditBadge`, `CharacterCard`, `CharacterPicker`, `DialogueLine`).
- **File naming**: `snake_case` for Dart files. Screen files prefixed with screen name (e.g., `dashboard_screen.dart`).

### Terraform
- **Format**: `terraform fmt` on every commit.
- **Backend**: S3 + DynamoDB lock. Separate state files per environment.
- **Modules**: Reusable modules for VPC, RDS, Lambda, SQS, ElastiCache, API Gateway.
- **Variables**: No hardcoded values. Use `terraform.tfvars` per environment.

### General
- **Secrets**: Never commit secrets. Use `.env` files (gitignored) for local dev, AWS Secrets Manager / Parameter Store in cloud.
- **Branch strategy**: Feature branches off `main`. PR required for merge. CI must pass before merge.
- **Commit messages**: Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`).
- **Database**: All schema changes via Alembic migrations. Never modify tables manually.

---

## Behavior Rules

1. **Read docs before coding** — Every feature has a specification in `docs/Dramatix/`. Read the relevant docs before implementing.
2. **Feature IDs are canonical** — Reference features by their ID (e.g., `F-003`, `F-101`) in commits, PRs, and comments.
3. **Never commit secrets** — No API keys, passwords, or tokens in code. Use environment variables.
4. **Run tests before pushing** — `dart test` (Flutter), `pytest` (Python). CI enforces this.
5. **Run linters before committing** — `dart analyze` and `ruff check` must pass.
6. **Use feature branches** — Branch naming: `feat/F-XXX-short-description` or `fix/issue-description`.
7. **Use Cubits for state management** — Extend `Cubit<State>` from `package:flutter_bloc`. States are immutable with `copyWith`. Use `BlocBuilder`/`BlocSelector` for reactive UI, `context.read<Cubit>()` for method calls. DI plain services via `RepositoryProvider`.
8. **Service classes extend `BaseService`** — All backend logic lives in injectable services. Route handlers are thin — validate, call service, return response.
9. **SQLModel for everything** — One class = DB table + API schema. Use SQLModel's relationship helpers for joins.
10. **WebSocket events follow protocol** — Events documented in [Architecture](docs/Dramatix/architecture.md#websocket-protocol-generation-progress-streaming). Include `seq` numbers.
11. **API responses are always versioned** — Routes under `/api/v1/`. Breaking changes get a new version.
12. **Follow the brand voice** — UI labels and copy use the Director's Mindset metaphor (cast, write, direct). See [Branding](docs/Dramatix/branding.md).
13. **Free tier limits are enforced server-side** — Never trust client-side enforcement for credit balances, scene limits, or character counts.

---

## Document Map

| Document | Use When |
|----------|----------|
| `docs/Dramatix/README.md` | Understanding product concept, SWOT, target audience, and stack overview |
| `docs/Dramatix/features.md` | Implementing or modifying any user-facing feature; checking feature dependencies and acceptance criteria |
| `docs/Dramatix/architecture.md` | Changing backend services, pipeline logic, infrastructure, security, WebSocket protocol, or deployment |
| `docs/Dramatix/schema.md` | Designing or modifying database tables, API schemas, entity relationships, or JSON structures |
| `docs/Dramatix/screens.md` | Implementing UI screens, shared components, navigation, or screen states (loading/empty/error) |
| `docs/Dramatix/user_flow.md` | Understanding end-to-end user journeys, error handling flows, and feature-to-flow mapping |
| `docs/Dramatix/roadmap.md` | Prioritizing features, planning milestones, estimating effort, or determining implementation order |
| `docs/Dramatix/monetization.md` | Implementing credit system, subscription logic, pricing, payment flows, or tier checks |
| `docs/Dramatix/risk_log.md` | Assessing technical risk, implementing mitigations, or responding to incidents |
| `docs/Dramatix/branding.md` | Writing UI copy, designing components, choosing colors/typography, or crafting error messages |
| `docs/Dramatix/user_personas.md` | Prioritizing features for specific user segments, designing persona-specific UX, or writing marketing copy |

---

## Key Commands

### Local Development

```bash
# Start full local stack (FastAPI + PostgreSQL + Redis + MinIO + worker)
docker compose up --build

# Stop and remove containers
docker compose down

# View logs
docker compose logs -f api
docker compose logs -f worker
```

### Backend (Python)

```bash
# Install dependencies
cd backend && pip install -r requirements.txt

# Run development server
cd backend && uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Run tests
cd backend && pytest

# Run linter
cd backend && ruff check .

# Run type checker
cd backend && mypy app/

# Create database migration
cd backend && alembic revision --autogenerate -m "description"

# Apply migrations
cd backend && alembic upgrade head

# Revert migration
cd backend && alembic downgrade -1
```

### Frontend (Flutter)

```bash
# Install dependencies
cd frontend && flutter pub get

# Run on connected device / emulator
cd frontend && flutter run

# Run tests
cd frontend && flutter test

# Run static analysis
cd frontend && flutter analyze

# Build APK (Android)
cd frontend && flutter build apk

# Build IPA (iOS)
cd frontend && flutter build ipa

# Code generation (json_serializable, freezed, etc.)
cd frontend && flutter pub run build_runner build --delete-conflicting-outputs
```

### Infrastructure (Terraform)

```bash
# Initialize Terraform
cd infra && terraform init

# Plan changes (dev environment)
cd infra && terraform plan -var-file=environments/dev/terraform.tfvars

# Apply changes
cd infra && terraform apply -var-file=environments/dev/terraform.tfvars

# Format HCL files
cd infra && terraform fmt -recursive
```

---

## Assumptions (Pending Confirmation)

The following structural decisions are **derived from docs but not explicitly confirmed**:

1. **Monorepo structure** — `frontend/` and `backend/` as sibling directories under the project root. The docs do not specify; this is the most common layout for Flutter + Python projects.
2. **State management** — flutter_bloc with Cubit pattern. Confirmed by project lead (June 2025). Replaces the previous Provider/Riverpod placeholder.
3. **Python line length** — Set to 100 (Black default is 88). A reasonable compromise for readability.
4. **Dart line length** — Set to 80 (standard `dart format` default).
5. **Test directories** — `tests/` in backend, `test/` in frontend. Standard for each ecosystem.
6. **Flutter project initial location** — Assumed `frontend/` at root. Could also be `app/`, `mobile/`, or the Flutter project could be at root (replacing `frontend/` with the lib directory directly).
