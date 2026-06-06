"""Character model — SQLModel entity for character profiles.

A Character belongs to a User (cast library) and optionally to a Story.
It defines visual, voice, and personality attributes used during AI generation.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

import sqlalchemy as sa
from sqlalchemy import Column, String
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel


class Character(SQLModel, table=True):
    """A character profile with visual, voice, and personality attributes."""

    __tablename__ = "characters"

    character_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique character identifier",
    )
    user_id: uuid.UUID = Field(
        foreign_key="users.user_id",
        index=True,
        description="Owner of this character profile",
    )
    story_id: Optional[uuid.UUID] = Field(
        default=None,
        foreign_key="stories.story_id",
        index=True,
        description="Story this character is cast in (null if only in cast library)",
    )
    name: str = Field(
        default="",
        max_length=100,
        description="Character name",
    )
    role: Optional[str] = Field(
        default=None,
        max_length=50,
        description="Role descriptor (protagonist, antagonist, supporting, etc.)",
    )
    visual_attributes: dict = Field(
        default_factory=dict,
        sa_column=Column(JSON, default=dict, server_default=sa.text("'{}'")),
        description="Appearance, age, style, clothing, body language",
    )
    voice_attributes: dict = Field(
        default_factory=dict,
        sa_column=Column(JSON, default=dict, server_default=sa.text("'{}'")),
        description="Tone, accent, pitch, speaking pace, emotional range",
    )
    personality_traits: list = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'")),
        description="Key personality trait labels",
    )
    speech_patterns: dict = Field(
        default_factory=dict,
        sa_column=Column(JSON, default=dict, server_default=sa.text("'{}'")),
        description="Catchphrases, vocabulary style, sentence complexity",
    )
    relationships: list = Field(
        default_factory=list,
        sa_column=Column(JSON, default=list, server_default=sa.text("'[]'")),
        description="How this character relates to others in the story",
    )
    is_cast_member: bool = Field(
        default=False,
        description="Whether this character is saved to the user's reusable cast library",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Character creation timestamp (UTC)",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last update timestamp (UTC)",
    )
