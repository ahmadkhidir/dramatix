"""CharacterRef model — reference images for character visual consistency.

Each character can have up to 3 reference images (enforced at service layer).
Images are either user-uploaded or system-generated via AI.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import RefGeneratedBy, RefImageType


class CharacterRef(SQLModel, table=True):
    """A reference image for a Character used to anchor visual consistency.

    Max 3 reference images per character (enforced at service layer).
    """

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
    image_type: RefImageType = Field(
        default=RefImageType.portrait,
        sa_column=Column(
            sa.Enum(RefImageType, name="ref_image_type"), nullable=False
        ),
        description="Type of reference image",
    )
    generated_by: RefGeneratedBy = Field(
        default=RefGeneratedBy.user_uploaded,
        sa_column=Column(
            sa.Enum(RefGeneratedBy, name="ref_generated_by"), nullable=False
        ),
        description="Whether the image was uploaded by the user or auto-generated",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Upload/generation timestamp (UTC)",
    )
