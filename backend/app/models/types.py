"""TypedDict definitions for structured JSONB column contents.

Each TypedDict matches the JSON Schema object definition in
`docs/Dramatix/schema.md`. These provide static type checking and
IDE autocompletion for JSONB fields — DB storage remains JSON/JSONB.

Inheritance note: TypedDicts with all-optional fields use `total=False`
so partial dicts are structurally valid (which is the runtime reality
for JSONB columns that may contain sparse data).
"""

from __future__ import annotations

from typing import NotRequired, TypedDict
from uuid import UUID

# ──────────────────────────────────────────────
# User
# ──────────────────────────────────────────────


class UserPreferences(TypedDict, total=False):
    """User-level settings stored in `users.preferences` JSONB."""

    notifications_enabled: bool
    """Whether push notifications are enabled (default: true)."""

    default_language: str
    """Default ISO language code for new stories (default: 'en')."""


# ──────────────────────────────────────────────
# Character
# ──────────────────────────────────────────────


class CharacterRelation(TypedDict):
    """An entry in `characters.relationships` JSONB array."""

    character_id: UUID
    """UUID of the related character."""

    description: NotRequired[str]
    """Free-text description of the relationship dynamic (max 500 chars)."""


# ──────────────────────────────────────────────
# Scene
# ──────────────────────────────────────────────


class DialogueLine(TypedDict):
    """An entry in `scenes.dialogue_script` JSONB array."""

    speaker_id: UUID
    """Character UUID delivering this line."""

    line_text: str
    """The dialogue text spoken by the character (max 2000 chars)."""

    emotion: NotRequired[str]
    """Emotional delivery: neutral, angry, sad, joyful, scared, etc. (default: neutral)."""

    pause_before_ms: NotRequired[int]
    """Pause duration before this line in milliseconds (default: 0)."""

    pause_after_ms: NotRequired[int]
    """Pause duration after this line in milliseconds (default: 0)."""

    intensity: NotRequired[str]
    """Delivery intensity: low, medium, high (default: medium)."""


# ──────────────────────────────────────────────
# GenerationJob
# ──────────────────────────────────────────────


class GenerationParameters(TypedDict, total=False):
    """Contents of `generation_jobs.parameters` JSONB.

    Generation parameters sent to the AI provider.
    """

    prompt_text: str
    """The full prompt text sent to the provider."""

    negative_prompt: str
    """Optional negative prompt text."""

    width: int
    """Output width in pixels."""

    height: int
    """Output height in pixels."""

    num_steps: int
    """Number of inference steps."""

    seed: int | None
    """Random seed for reproducibility (null for random)."""

    cfg_scale: float
    """Classifier-free guidance scale (1-30)."""


class GenerationResult(TypedDict, total=False):
    """Contents of `generation_jobs.result` JSONB.

    Normalized result from the AI provider.
    """

    output_url: str
    """URL to the generated output in object storage."""

    provider_job_id: str
    """Provider-side job identifier for traceability."""

    duration_ms: int
    """Generation duration on provider side in milliseconds."""

    provider_metadata: dict
    """Provider-specific raw response metadata."""


# ──────────────────────────────────────────────
# ContinuityState
# ──────────────────────────────────────────────


class CharacterStateEntry(TypedDict):
    """An entry in `continuity_states.character_states` JSONB array."""

    character_id: UUID
    """Character UUID."""

    character_name: str
    """Character name (denormalized for quick reference, max 100 chars)."""

    emotional_state: NotRequired[str]
    """Current emotional state of the character (max 100 chars)."""

    position: NotRequired[str]
    """Current position / setting context (max 200 chars)."""

    last_line_spoken: NotRequired[str]
    """Most recent line spoken by this character (max 2000 chars)."""

    last_scene_index: NotRequired[int]
    """Index of the last scene this character appeared in."""


class EmotionalTimelineEntry(TypedDict):
    """An entry in `continuity_states.emotional_timeline` JSONB array."""

    segment_index: int
    """Segment/scene index."""

    emotional_tone: str
    """Emotional tone at this point in the story (max 100 chars)."""

    intensity: NotRequired[str]
    """Emotional intensity level: low, medium, high (default: medium)."""


# ──────────────────────────────────────────────
# ModelProvider
# ──────────────────────────────────────────────


class AdapterConfig(TypedDict, total=False):
    """Contents of `model_providers.adapter_config` JSONB.

    Provider-specific adapter configuration.
    """

    api_endpoint: str
    """Base API URL for this provider."""

    api_version: str
    """API version string used in requests (max 50 chars)."""

    max_retries: int
    """Maximum retry attempts for failed API calls (default: 3)."""

    timeout_seconds: int
    """Request timeout in seconds (default: 120)."""

    extra_params: dict
    """Provider-specific extra configuration parameters (free-form JSON)."""
