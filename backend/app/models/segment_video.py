"""SegmentVideo model — SQLModel entity for Stage 2 generation output.

The final animated video segment with synchronized dialogue, lip-sync,
and character performance.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Float, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import ModelTier


class SegmentVideo(SQLModel, table=True):
    """Stage 2 output — the final animated video segment."""

    __tablename__ = "segment_videos"

    video_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique video identifier",
    )
    segment_id: uuid.UUID = Field(
        foreign_key="segments.segment_id",
        index=True,
        description="Segment that produced this video",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Parent story (denormalized for query performance)",
    )
    video_url: str = Field(
        default="",
        max_length=500,
        description="URL to the video file in object storage / CDN",
    )
    thumbnail_url: str | None = Field(
        default=None,
        max_length=500,
        description="Video thumbnail URL",
    )
    duration_ms: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Video duration in milliseconds",
    )
    width: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Video width in pixels",
    )
    height: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Video height in pixels",
    )
    fps: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Frames per second",
    )
    file_size_bytes: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Video file size in bytes",
    )
    model_used: ModelTier = Field(
        default=ModelTier.spotlight,
        sa_column=Column(
            sa.Enum(ModelTier, name="model_tier"), nullable=False
        ),
        description="AI model tier that generated this video",
    )
    provider_used: str | None = Field(
        default=None,
        max_length=50,
        description="AI provider that generated the video",
    )
    quality_score: float | None = Field(
        default=None,
        sa_column=Column(Float, nullable=True),
        description="QualityValidator score (0.0 to 1.0)",
    )
    generation_time_ms: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Time taken to generate this video in milliseconds",
    )
    generated_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Generation timestamp (UTC)",
    )
