"""CharacterRelationship model — SQLModel entity for directional character relationships.

A CharacterRelationship defines a directed edge from one character to another
within a story, with a free-text description of the dynamic
(e.g., "mentors", "secretly admires", "father and son").

Enforces UNIQUE(story_id, from_character_id, to_character_id).

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel


class CharacterRelationship(SQLModel, table=True):
    """A directional relationship between two characters within a story."""

    __tablename__ = "character_relationships"
    __table_args__ = (
        UniqueConstraint(
            "story_id", "from_character_id", "to_character_id",
            name="uq_character_relationships_story_from_to",
        ),
    )

    relationship_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique relationship identifier",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Story this relationship belongs to (relationships are story-scoped)",
    )
    from_character_id: uuid.UUID = Field(
        foreign_key="characters.character_id",
        index=True,
        description="Subject character — the one who holds this relationship perspective",
    )
    to_character_id: uuid.UUID = Field(
        foreign_key="characters.character_id",
        index=True,
        description="Target character — the one the relationship is directed toward",
    )
    description: str = Field(
        default="",
        max_length=500,
        description="Free-text description of the dynamic (e.g., 'mentors', 'secretly admires')",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Relationship creation timestamp (UTC)",
    )
