"""Story model — SQLModel entity for story projects.

A Story is a dialogue-driven video project owned by a User.
It contains Characters, Scenes, and a ContinuityState.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

import sqlalchemy as sa
from sqlalchemy import Column
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel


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
        description="Story concept / premise text",
    )
    genre: Optional[str] = Field(
        default=None,
        max_length=50,
        description="Story genre",
    )
    audience: Optional[str] = Field(
        default=None,
        max_length=50,
        description="Target audience",
    )
    dialogue_style: Optional[str] = Field(
        default=None,
        max_length=30,
        description="Overall conversational tone",
    )
    model_selection: str = Field(
        default="Spotlight",
        max_length=30,
        description="AI model tier selected for generation",
    )
    aspect_ratio: str = Field(
        default="9:16",
        max_length=10,
        description="Output video aspect ratio",
    )
    language: str = Field(
        default="en",
        max_length=10,
        description="ISO language code for dialogue",
    )
    status: str = Field(
        default="draft",
        max_length=20,
        description="Current lifecycle state",
    )
    cover_image_url: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Cover / thumbnail image URL",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Story creation timestamp (UTC)",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last modification timestamp (UTC)",
    )
    deleted_at: Optional[datetime] = Field(
        default=None,
        sa_column=Column(sa.DateTime(timezone=True), nullable=True),
        description="Soft-delete timestamp (null = active)",
    )
