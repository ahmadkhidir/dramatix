"""GenerationJob model — SQLModel entity for per-attempt generation tracking.

Records each generation attempt — one job per stage per attempt.
Tracks which model was used, parameters sent, timing, cost, and result.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

import sqlalchemy as sa
from sqlalchemy import Column, Integer, String
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel


class GenerationJob(SQLModel, table=True):
    """Records each generation attempt — one per stage per attempt."""

    __tablename__ = "generation_jobs"

    job_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique job identifier",
    )
    segment_id: uuid.UUID = Field(
        foreign_key="segments.segment_id",
        index=True,
        description="Segment being generated",
    )
    story_id: uuid.UUID = Field(
        foreign_key="stories.story_id",
        index=True,
        description="Parent story (denormalized)",
    )
    stage: str = Field(
        max_length=10,
        description="Which pipeline stage: stage1 or stage2",
    )
    model_label: str = Field(
        default="Spotlight",
        max_length=30,
        description="User-facing model name (Spotlight, Limelight, Premiere)",
    )
    provider: str = Field(
        default="",
        max_length=50,
        description="Actual AI provider used",
    )
    provider_model_id: Optional[str] = Field(
        default=None,
        max_length=100,
        description="Provider-specific model identifier",
    )
    status: str = Field(
        default="queued",
        max_length=15,
        description="Current job status: queued, running, completed, failed, cancelled",
    )
    attempt: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Attempt number (0 = first attempt)",
    )
    parameters: dict = Field(
        default_factory=dict,
        sa_column=Column(JSON, default=dict, server_default=sa.text("'{}'")),
        description="Generation parameters sent to the provider",
    )
    result: Optional[dict] = Field(
        default=None,
        sa_column=Column(JSON, nullable=True),
        description="Normalized result from the provider",
    )
    error: Optional[str] = Field(
        default=None,
        description="Error message if the job failed",
    )
    cost_estimate: Optional[float] = Field(
        default=None,
        description="Estimated cost for this generation attempt",
    )
    requested_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="When the job was enqueued (UTC)",
    )
    started_at: Optional[datetime] = Field(
        default=None,
        sa_column=Column(sa.DateTime(timezone=True), nullable=True),
        description="When processing began (UTC)",
    )
    completed_at: Optional[datetime] = Field(
        default=None,
        sa_column=Column(sa.DateTime(timezone=True), nullable=True),
        description="When the job finished (UTC)",
    )
