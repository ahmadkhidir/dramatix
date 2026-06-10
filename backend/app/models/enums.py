"""Canonical enum types for Dramatix data model.

All enum values match the JSON Schema 2020-12 definitions in
`docs/Dramatix/schema.md`. Enums inherit from `enum.StrEnum` so they
serialize as their value strings automatically.

Enums used with `sa.Enum` in SQLModel columns create PostgreSQL
ENUM types with unique names for DB-level constraint enforcement.
"""

import enum

# ──────────────────────────────────────────────
# Shared / Reusable
# ──────────────────────────────────────────────


class ModelTier(enum.StrEnum):
    """User-facing AI model tier."""

    spotlight = "spotlight"
    limelight = "limelight"
    premiere = "premiere"


class AspectRatio(enum.StrEnum):
    """Output video / image aspect ratio."""

    portrait = "9:16"
    landscape = "16:9"
    square = "1:1"


# ──────────────────────────────────────────────
# Story
# ──────────────────────────────────────────────


class Audience(enum.StrEnum):
    """Target audience for a story."""

    general = "general"
    kids = "kids"
    teens = "teens"
    adults = "adults"


class StoryStatus(enum.StrEnum):
    """Lifecycle state of a story project."""

    draft = "draft"
    planning = "planning"
    generating = "generating"
    completed = "completed"
    failed = "failed"


# ──────────────────────────────────────────────
# CharacterRef
# ──────────────────────────────────────────────


class RefImageType(enum.StrEnum):
    """Type of character reference image."""

    portrait = "portrait"
    full_body = "full_body"
    expression_sheet = "expression_sheet"
    action_pose = "action_pose"


class RefGeneratedBy(enum.StrEnum):
    """How the reference image was sourced."""

    user_uploaded = "user_uploaded"
    system_generated = "system_generated"


# ──────────────────────────────────────────────
# Scene
# ──────────────────────────────────────────────


class TransitionIn(enum.StrEnum):
    """How a scene begins."""

    cut = "cut"
    fade_in = "fade_in"
    dissolve = "dissolve"
    wipe = "wipe"
    zoom_in = "zoom_in"
    iris_in = "iris_in"
    none = "none"


class TransitionOut(enum.StrEnum):
    """How a scene ends."""

    cut = "cut"
    fade_out = "fade_out"
    dissolve = "dissolve"
    wipe = "wipe"
    zoom_out = "zoom_out"
    iris_out = "iris_out"
    none = "none"


class DialogueEmotion(enum.StrEnum):
    """Emotional delivery annotation for a dialogue line.

    Used inside the JSONB `dialogue_script` array — not a DB-level enum.
    """

    neutral = "neutral"
    angry = "angry"
    sad = "sad"
    joyful = "joyful"
    scared = "scared"
    sarcastic = "sarcastic"
    surprised = "surprised"
    thoughtful = "thoughtful"
    tense = "tense"
    playful = "playful"
    serious = "serious"
    amused = "amused"
    confused = "confused"
    dismissive = "dismissive"
    pleading = "pleading"


class DialogueIntensity(enum.StrEnum):
    """Delivery intensity for a dialogue line.

    Used inside the JSONB `dialogue_script` array — not a DB-level enum.
    """

    low = "low"
    medium = "medium"
    high = "high"


# ──────────────────────────────────────────────
# Segment
# ──────────────────────────────────────────────


class SegmentStatus(enum.StrEnum):
    """Stage of a segment in the two-stage generation pipeline."""

    pending = "pending"
    stage1_running = "stage1_running"
    stage1_completed = "stage1_completed"
    stage2_running = "stage2_running"
    completed = "completed"
    failed = "failed"
    user_review = "user_review"


# ──────────────────────────────────────────────
# Export
# ──────────────────────────────────────────────


class ExportFormat(enum.StrEnum):
    """Export output format type."""

    full_story = "full_story"
    individual_scenes = "individual_scenes"
    audio_only = "audio_only"


class ExportResolution(enum.StrEnum):
    """Output video resolution."""

    hd = "720p"
    full_hd = "1080p"
    four_k = "4K"


class ExportStatus(enum.StrEnum):
    """State of an export job."""

    queued = "queued"
    processing = "processing"
    completed = "completed"
    failed = "failed"


# ──────────────────────────────────────────────
# GenerationJob
# ──────────────────────────────────────────────


class PipelineStage(enum.StrEnum):
    """Which pipeline stage a generation job represents."""

    stage1 = "stage1"
    stage2 = "stage2"


class JobStatus(enum.StrEnum):
    """Current state of a generation job."""

    queued = "queued"
    running = "running"
    completed = "completed"
    failed = "failed"
    cancelled = "cancelled"


# ──────────────────────────────────────────────
# ModelProvider
# ──────────────────────────────────────────────


class ModelCapability(enum.StrEnum):
    """Generation capability a model provider can support."""

    image_generation = "image_generation"
    video_generation = "video_generation"
    text_generation = "text_generation"


# ──────────────────────────────────────────────
# CreditTransaction
# ──────────────────────────────────────────────


class TransactionType(enum.StrEnum):
    """Category of credit balance change."""

    grant = "grant"
    purchase = "purchase"
    subscription_renewal = "subscription_renewal"
    referral_bonus = "referral_bonus"
    generation = "generation"
    regeneration = "regeneration"
    export = "export"
    refund = "refund"
    expiry = "expiry"
    admin_adjustment = "admin_adjustment"


class ReferenceEntityType(enum.StrEnum):
    """Type of entity referenced by a credit transaction."""

    story = "story"
    segment = "segment"
    export = "export"
    payment = "payment"
    referral = "referral"
    subscription = "subscription"
