"""Scene model — SQLModel entity for story scenes.

A Scene belongs to a Story and defines the setting, characters present,
dialogue script, and transitions for a discrete section of the narrative.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel

from app.models.enums import TransitionIn, TransitionOut
from app.models.types import DialogueLine


class Scene(SQLModel, table=True):
    """A discrete scene within a Story, ordered by index."""

    __tablename__ = "scenes"

    scene_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique scene identifier",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Parent story",
    )
    index: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Scene order within the story (unique per story)",
    )
    title: str | None = Field(
        default=None,
        max_length=255,
        description="Optional scene title",
    )
    setting_description: str | None = Field(
        default=None,
        max_length=5000,
        description=(
            "Free-text description of location, time of day, "
            "lighting, atmosphere details"
        ),
    )
    mood: str | None = Field(
        default=None,
        max_length=100,
        description="Emotional tone of the scene",
    )
    characters_present: list[str] = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'::jsonb")),
        description="UUIDs of characters appearing in this scene",
    )
    primary_speaker: uuid.UUID | None = Field(
        default=None,
        sa_column=Column(UUID(as_uuid=True), nullable=True),
        description="Character with the most dialogue in this scene",
    )
    primary_listener: uuid.UUID | None = Field(
        default=None,
        sa_column=Column(UUID(as_uuid=True), nullable=True),
        description="Character primarily being addressed",
    )
    dialogue_script: list[DialogueLine] = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'::jsonb")),
        description=(
            "Ordered dialogue lines: [{speaker_id, line_text, emotion, "
            "pause_before_ms, pause_after_ms, intensity}, ...]"
        ),
    )
    transition_in: TransitionIn | None = Field(
        default=None,
        sa_column=Column(
            sa.Enum(TransitionIn, name="transition_in"), nullable=True
        ),
        description="How this scene begins",
    )
    transition_out: TransitionOut | None = Field(
        default=None,
        sa_column=Column(
            sa.Enum(TransitionOut, name="transition_out"), nullable=True
        ),
        description="How this scene ends",
    )
    estimated_duration_sec: int | None = Field(
        default=None,
        description="Estimated scene duration based on dialogue and pacing",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Scene creation timestamp (UTC)",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last modification timestamp (UTC)",
    )

    # Unique constraint: each scene has a unique index within its story
    __table_args__ = (
        sa.UniqueConstraint("story_id", "index", name="uq_scene_index_per_story"),
    )
