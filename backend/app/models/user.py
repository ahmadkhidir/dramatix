"""User model — SQLModel entity for application-level user profiles.

Firebase Auth provides identity (JWT); this table stores
Dramatix-specific preferences and profile data.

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


class User(SQLModel, table=True):
    """A registered Dramatix user.

    Firebase Auth manages authentication; this entity stores
    profile, preferences, and account metadata.
    """

    __tablename__ = "users"

    user_id: uuid.UUID = Field(
        default_factory=uuid.uuid4,
        sa_column=Column(UUID(as_uuid=True), primary_key=True),
        description="Unique user identifier",
    )
    firebase_uid: str = Field(
        sa_column=Column(String(128), unique=True, index=True),
        description="Firebase Auth unique identifier",
    )
    email: str = Field(
        sa_column=Column(String(320), unique=True, index=True),
        description="User email address (from auth provider)",
    )
    display_name: str = Field(
        default="",
        sa_column=Column(String(100)),
        description="Public display name",
    )
    preferences: dict = Field(
        default_factory=dict,
        sa_column=Column(JSON, default=dict, server_default=sa.text("'{}'")),
        description="User-level settings (theme, notifications, default language)",
    )
    avatar_url: Optional[str] = Field(
        default=None,
        sa_column=Column(String(500)),
        description="URL to user's avatar image",
    )
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Account creation timestamp (UTC)",
    )
    updated_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last profile update timestamp (UTC)",
    )
    last_active_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        sa_column=Column(sa.DateTime(timezone=True), nullable=False),
        description="Last user activity timestamp (UTC)",
    )
