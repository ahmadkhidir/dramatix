"""Export model — SQLModel entity for video export jobs.

A video export job delivers the final merged video (or individual scenes
/ audio extract) to the user. Video assembly and subtitle burn-in are
handled by Merge All prior to export.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Float, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import AspectRatio, ExportFormat, ExportResolution, ExportStatus


class Export(SQLModel, table=True):
    """A video export job — delivery of final video to the user."""

    __tablename__ = "exports"

    export_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique export identifier",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Story being exported",
    )
    user_id: uuid.UUID = Field(
        foreign_key="users.user_id",
        index=True,
        description="User who initiated the export",
    )
    format: ExportFormat = Field(
        sa_column=Column(
            sa.Enum(ExportFormat, name="export_format"), nullable=False
        ),
        description="Export format type",
    )
    aspect_ratio: AspectRatio = Field(
        default=AspectRatio.portrait,
        sa_column=Column(
            sa.Enum(AspectRatio, name="aspect_ratio"), nullable=False
        ),
        description="Output aspect ratio (inherited from story setup)",
    )
    resolution: ExportResolution = Field(
        default=ExportResolution.full_hd,
        sa_column=Column(
            sa.Enum(ExportResolution, name="export_resolution"), nullable=False
        ),
        description="Output resolution (locked at generation time)",
    )
    subtitle_included: bool = Field(
        default=False,
        description="Whether subtitles are burned into the video",
    )
    status: ExportStatus = Field(
        default=ExportStatus.queued,
        sa_column=Column(
            sa.Enum(ExportStatus, name="export_status"), nullable=False
        ),
        description="Current export job status",
    )
    output_url: str | None = Field(
        default=None,
        max_length=500,
        description="URL to the exported file in object storage",
    )
    file_size_bytes: int | None = Field(
        default=None,
        sa_column=Column(Integer, nullable=True),
        description="Exported file size in bytes",
    )
    credits_consumed: float | None = Field(
        default=None,
        sa_column=Column(Float, nullable=True),
        description="Credits consumed by this export",
    )
    error_message: str | None = Field(
        default=None,
        description="Error details if export failed",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Export request timestamp (UTC)",
    )
    completed_at: datetime | None = Field(
        default=None,
        sa_column=Column(sa.DateTime(timezone=True), nullable=True),
        description="Export completion timestamp (UTC)",
    )
