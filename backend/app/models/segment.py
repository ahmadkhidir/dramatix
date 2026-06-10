"""Segment model — SQLModel entity for generation pipeline units.

One Segment represents one Scene processed through the two-stage
generation pipeline. Tracks stage1/stage2 prompts, retry counts, and
the current status in the pipeline lifecycle.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import SegmentStatus


class Segment(SQLModel, table=True):
    """A generation unit — one Scene through the two-stage pipeline."""

    __tablename__ = "segments"

    segment_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique segment identifier",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Parent story",
    )
    scene_id: uuid.UUID = Field(
        foreign_key="scenes.scene_id",
        index=True,
        description="Scene this segment represents",
    )
    index: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Segment order within the story (unique per story)",
    )
    stage1_prompt: str | None = Field(
        default=None,
        max_length=10000,
        description="Full prompt text sent to the image model for scene generation",
    )
    stage2_prompt: str | None = Field(
        default=None,
        max_length=10000,
        description="Full prompt text sent to the video model",
    )
    status: SegmentStatus = Field(
        default=SegmentStatus.pending,
        sa_column=Column(
            sa.Enum(SegmentStatus, name="segment_status"), nullable=False
        ),
        description="Current stage in the two-stage pipeline",
    )
    stage1_retry_count: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Number of Stage 1 regeneration attempts (max 3)",
    )
    stage2_retry_count: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Number of Stage 2 regeneration attempts (max 3)",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Segment creation timestamp (UTC)",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last status change timestamp (UTC)",
    )

    # Unique constraint: each segment has a unique index within its story
    __table_args__ = (
        sa.UniqueConstraint(
            "story_id", "index", name="uq_segment_index_per_story"
        ),
    )
