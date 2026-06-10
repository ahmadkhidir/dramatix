"""SceneImage model — SQLModel entity for Stage 1 generation output.

A generated image that captures all characters, setting, and spatial layout
for a scene. Serves as the primary visual anchor for Stage 2 video generation.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import ModelTier


class SceneImage(SQLModel, table=True):
    """Stage 1 output — the generated scene image for a segment."""

    __tablename__ = "scene_images"

    image_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique image identifier",
    )
    segment_id: uuid.UUID = Field(
        foreign_key="segments.segment_id",
        index=True,
        description="Segment that produced this image",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Parent story (denormalized for query performance)",
    )
    image_url: str = Field(
        default="",
        max_length=500,
        description="URL to the full-resolution scene image",
    )
    thumbnail_url: str | None = Field(
        default=None,
        max_length=500,
        description="URL to a thumbnail version for previews",
    )
    width: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Image width in pixels",
    )
    height: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Image height in pixels",
    )
    model_used: ModelTier = Field(
        default=ModelTier.spotlight,
        sa_column=Column(
            sa.Enum(ModelTier, name="model_tier"), nullable=False
        ),
        description="AI model tier that generated this image",
    )
    provider_used: str | None = Field(
        default=None,
        max_length=50,
        description="AI provider that generated the image",
    )
    prompt_used: str | None = Field(
        default=None,
        description="The Stage 1 prompt that produced this image",
    )
    generation_time_ms: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Time taken to generate this image in milliseconds",
    )
    generated_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Generation timestamp (UTC)",
    )
