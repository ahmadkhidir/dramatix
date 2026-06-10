"""CreditTransaction model — SQLModel entity for credit balance audit trail.

Records every credit balance change — additions (purchases, grants, referrals,
subscription renewals) and deductions (generation, regeneration, exports).
Provides a full audit trail for billing and support.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import uuid
from datetime import UTC, datetime

import sqlalchemy as sa
from sqlalchemy import Column, Float
from sqlalchemy.dialects.postgresql import UUID
from sqlmodel import Field, SQLModel

from app.models.enums import ReferenceEntityType, TransactionType


class CreditTransaction(SQLModel, table=True):
    """Records every credit balance change for audit trail."""

    __tablename__ = "credit_transactions"

    transaction_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique transaction identifier",
    )
    user_id: uuid.UUID = Field(
        foreign_key="users.user_id",
        index=True,
        description="User whose balance changed",
    )
    type: TransactionType = Field(
        sa_column=Column(
            sa.Enum(TransactionType, name="transaction_type"), nullable=False
        ),
        description="Category of credit change",
    )
    amount: float = Field(
        sa_column=Column(Float, nullable=False),
        description=(
            "Number of credits added (positive) or consumed (negative). "
            "Supports fractional credits."
        ),
    )
    description: str | None = Field(
        default=None,
        max_length=255,
        description="Human-readable description of the transaction",
    )
    balance_after: float = Field(
        sa_column=Column(Float, nullable=False),
        description="User's total credit balance after this transaction",
    )
    reference_id: str | None = Field(
        default=None,
        max_length=100,
        description=(
            "Optional reference to related entity"
            " (story_id, segment_id, payment_intent_id)"
        ),
    )
    reference_type: ReferenceEntityType | None = Field(
        default=None,
        sa_column=Column(
            sa.Enum(ReferenceEntityType, name="reference_entity_type"),
            nullable=True,
        ),
        description="Type of entity referenced by reference_id",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(UTC),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Transaction timestamp (UTC)",
    )
