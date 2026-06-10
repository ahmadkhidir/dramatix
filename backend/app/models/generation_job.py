"""GenerationJob model — SQLModel entity for per-attempt generation tracking.

Records each generation attempt — one job per stage per attempt.
Tracks which model was used, parameters sent, timing, cost, and result.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Float, Integer
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel

from app.models.enums import JobStatus, ModelTier, PipelineStage
from app.models.types import GenerationParameters, GenerationResult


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
        description="Parent story",
    )
    stage: PipelineStage = Field(
        sa_column=Column(
            sa.Enum(PipelineStage, name="pipeline_stage"), nullable=False
        ),
        description="Which pipeline stage this job represents",
    )
    model_label: ModelTier = Field(
        default=ModelTier.spotlight,
        sa_column=Column(
            sa.Enum(ModelTier, name="model_tier"), nullable=False
        ),
        description="User-facing model tier used for this generation",
    )
    provider: str = Field(
        default="",
        max_length=50,
        description="Actual AI provider used",
    )
    provider_model_id: str | None = Field(
        default=None,
        max_length=100,
        description="Provider-specific model identifier",
    )
    status: JobStatus = Field(
        default=JobStatus.queued,
        sa_column=Column(
            sa.Enum(JobStatus, name="job_status"), nullable=False
        ),
        description="Current job status",
    )
    attempt: int = Field(
        default=0,
        sa_column=Column(Integer, nullable=False),
        description="Attempt number (0 = first attempt)",
    )
    parameters: GenerationParameters = Field(
        default_factory=dict,
        sa_column=Column(JSON, default=dict, server_default=sa.text("'{}'::jsonb")),
        description="Generation parameters sent to the provider",
    )
    result: GenerationResult | None = Field(
        default=None,
        sa_column=Column(JSON, nullable=True),
        description="Normalized result from the provider",
    )
    error: str | None = Field(
        default=None,
        description="Error message if the job failed",
    )
    cost_estimate: float | None = Field(
        default=None,
        sa_column=Column(Float, nullable=True),
        description="Estimated cost in credits for this generation attempt",
    )
    requested_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="When the job was enqueued (UTC)",
    )
    started_at: datetime | None = Field(
        default=None,
        sa_column=Column(sa.DateTime(timezone=True), nullable=True),
        description="When processing began (UTC)",
    )
    completed_at: datetime | None = Field(
        default=None,
        sa_column=Column(sa.DateTime(timezone=True), nullable=True),
        description="When the job finished (UTC)",
    )
