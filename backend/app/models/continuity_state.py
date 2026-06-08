"""ContinuityState model — SQLModel entity for story continuity tracking.

Maintains the bridge between generated segments: tracks the last scene image,
emotional state, character states, and rolling plot summary. One state row
per story. Cached in Redis during generation; PostgreSQL is the canonical copy.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

import sqlalchemy as sa
from sqlalchemy import Column, Integer, String
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel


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
    last_scene_image_url: Optional[str] = Field(
        default=None,
        max_length=500,
        description="URL of the most recent scene image",
    )
    last_scene_image_id: Optional[uuid.UUID] = Field(
        default=None,
        sa_column=Column(UUID(as_uuid=True), nullable=True),
        description="Reference to the most recent SceneImage",
    )
    emotional_state: Optional[str] = Field(
        default=None,
        max_length=100,
        description="Current emotional tone",
    )
    last_speaker: Optional[str] = Field(
        default=None,
        max_length=100,
        description="Name of the character who spoke last",
    )
    last_action: Optional[str] = Field(
        default=None,
        description="Most recent significant action",
    )
    next_scene_hint: Optional[str] = Field(
        default=None,
        description="Preview of what happens next",
    )
    character_states: list = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'")),
        description="Per-character state entries",
    )
    emotional_timeline: list = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'")),
        description="Emotional arc across all completed segments",
    )
    plot_summary: Optional[str] = Field(
        default=None,
        description="Rolling plot summary for long-story context compression",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last state update timestamp (UTC)",
    )
