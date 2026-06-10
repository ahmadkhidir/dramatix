"""ModelProvider model — SQLModel entity for AI provider configuration.

Maps user-facing model labels (Spotlight, Limelight, Premiere) to
specific AI providers and their adapter settings. Each provider
declares its generation capabilities via the `capabilities` field.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.types import JSON
from sqlmodel import Field, SQLModel

from app.models.enums import ModelTier
from app.models.types import AdapterConfig


class ModelProvider(SQLModel, table=True):
    """Configuration entry mapping a model label to an AI provider.

    Each provider declares which generation stages it supports.
    A single provider may declare one or more capabilities.
    """

    __tablename__ = "model_providers"

    provider_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique provider configuration identifier",
    )
    model_label: ModelTier = Field(
        sa_column=Column(
            sa.Enum(ModelTier, name="model_tier"), unique=True, nullable=False
        ),
        description="User-facing model name",
    )
    provider_name: str = Field(
        max_length=50,
        description="AI provider name (Kling, Veo, Sora, Gemini, etc.)",
    )
    provider_model_id: str | None = Field(
        default=None,
        max_length=100,
        description="Provider-specific model identifier",
    )
    capabilities: list[str] = Field(
        default_factory=list,
        sa_column=Column(
            JSON,
            default=list,
            server_default=sa.text("'[]'"),
        ),
        description=(
            "Generation capabilities: 'image_generation' (Stage 1), "
            "'video_generation' (Stage 2), 'text_generation' (LLM). "
            "A model can declare one or more."
        ),
    )
    capability_descriptors: list[str] = Field(
        default_factory=list,
        sa_column=Column(
            JSON,
            default=list,
            server_default=sa.text("'[]'"),
        ),
        description="Human-readable capability tags (e.g., 'fast turnaround', 'expressive faces')",
    )
    adapter_config: AdapterConfig = Field(
        default_factory=dict,
        sa_column=Column(sa.JSON, default=dict, server_default=sa.text("'{}'")),
        description="Provider-specific adapter configuration",
    )
    fallback_provider_id: uuid.UUID | None = Field(
        default=None,
        foreign_key="model_providers.provider_id",
        description="Alternate provider to use if this one is unavailable",
    )
    is_active: bool = Field(
        default=True,
        description="Whether this provider is currently enabled",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Configuration creation timestamp (UTC)",
    )
