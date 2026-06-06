"""CharacterRef model — reference images for character visual consistency.

Each character can have up to 3 reference images (enforced at service layer).
Images are either user-uploaded (gallery/camera) or system-generated via AI.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import datetime, timezone
from typing import Literal

import sqlalchemy as sa
from sqlalchemy import Column, String
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel


class CharacterRef(SQLModel, table=True):
    """A reference image for a Character used to anchor visual consistency."""

    __tablename__ = "character_refs"

    ref_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique reference image identifier",
    )
    character_id: uuid.UUID = Field(
        foreign_key="characters.character_id",
        index=True,
        description="Character this reference image belongs to",
    )
    image_url: str = Field(
        max_length=500,
        description="URL to the reference image in object storage (R2/MinIO)",
    )
    image_type: str = Field(
        default="portrait",
        max_length=20,
        description="Type of reference image: portrait, full_body, expression_sheet, action_pose",
    )
    generated_by: str = Field(
        default="user_uploaded",
        max_length=20,
        description="Whether the image was uploaded by the user or auto-generated",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Upload/generation timestamp (UTC)",
    )
