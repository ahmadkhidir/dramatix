"""ContinuityState model — SQLModel entity for story continuity tracking.

Maintains the bridge between generated segments: tracks the last scene image,
emotional state, character states, and rolling plot summary. One state row
per story. Cached in Redis during generation; PostgreSQL is the canonical copy.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel

from app.models.types import CharacterStateEntry, EmotionalTimelineEntry


class ContinuityState(SQLModel, table=True):
    """Continuity bridge across story segments — one per story."""

    __tablename__ = "continuity_states"

    state_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique state identifier",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        unique=True,
        index=True,
        description="Story this continuity state tracks (one-to-one)",
    )
    last_segment_index: int = Field(
        default=-1,
        sa_column=Column(Integer, nullable=False),
        description="Index of the last completed segment (-1 if none)",
    )
    last_scene_image_url: str | None = Field(
        default=None,
        max_length=500,
        description="URL of the most recent scene image (visual anchor for next segment)",
    )
    last_scene_image_id: uuid.UUID | None = Field(
        default=None,
        sa_column=Column(UUID(as_uuid=True), nullable=True),
        description="Reference to the most recent SceneImage",
    )
    emotional_state: str | None = Field(
        default=None,
        max_length=100,
        description="Current emotional tone (e.g., 'tense', 'joyful', 'melancholic')",
    )
    last_speaker: str | None = Field(
        default=None,
        max_length=100,
        description="Name of the character who spoke last",
    )
    last_action: str | None = Field(
        default=None,
        description="Most recent significant action (e.g., 'Sarah exits left')",
    )
    next_scene_hint: str | None = Field(
        default=None,
        description="Preview of what happens next (for context-aware generation)",
    )
    character_states: list[CharacterStateEntry] = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'")),
        description="Per-character state entries (emotional state, position, last line)",
    )
    emotional_timeline: list[EmotionalTimelineEntry] = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'")),
        description="Emotional arc across all completed segments",
    )
    plot_summary: str | None = Field(
        default=None,
        description="Rolling plot summary for long-story context compression",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last state update timestamp (UTC)",
    )
