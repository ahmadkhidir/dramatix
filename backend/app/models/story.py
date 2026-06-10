"""Story model — SQLModel entity for story projects.

A Story is a dialogue-driven video project owned by a User.
It contains Characters, Scenes, and a ContinuityState.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import AspectRatio, Audience, ModelTier, StoryStatus


class Story(SQLModel, table=True):
    """A dialogue-driven video story project."""

    __tablename__ = "stories"

    story_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique story identifier",
    )
    user_id: uuid.UUID = Field(
        foreign_key="users.user_id",
        index=True,
        description="Owner of this story",
    )
    title: str = Field(
        default="",
        max_length=255,
        description="Story title",
    )
    premise: str = Field(
        default="",
        max_length=10000,
        description="Story concept / premise text",
    )
    genre: str | None = Field(
        default=None,
        max_length=50,
        description="Story genre (Drama, Comedy, Adventure, etc.)",
    )
    audience: Audience | None = Field(
        default=None,
        sa_column=Column(sa.Enum(Audience, name="audience"), nullable=True),
        description="Target audience for the story",
    )
    model_selection: ModelTier = Field(
        default=ModelTier.spotlight,
        sa_column=Column(sa.Enum(ModelTier, name="model_tier"), nullable=False),
        description="AI model tier selected for generation",
    )
    aspect_ratio: AspectRatio | None = Field(
        default=None,
        sa_column=Column(sa.Enum(AspectRatio, name="aspect_ratio"), nullable=True),
        description="Output video aspect ratio",
    )
    language: str = Field(
        default="en",
        max_length=10,
        description="ISO language code for dialogue",
    )
    status: StoryStatus = Field(
        default=StoryStatus.draft,
        sa_column=Column(sa.Enum(StoryStatus, name="story_status"), nullable=False),
        description="Current lifecycle state",
    )
    cover_image_url: str | None = Field(
        default=None,
        max_length=500,
        description="URL of the story cover image (R2/MinIO)",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Story creation timestamp (UTC)",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last modification timestamp (UTC)",
    )
