"""Initial schema — users, stories, characters, character_refs, scenes, model_providers.

Creates all core tables for Phase 1 MVP.
See docs/Dramatix/schema.md for entity definitions.

Revision ID: 0001
Revises: None
Create Date: 2026-06-07
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

# revision identifiers, used by Alembic.
revision: str = "0001"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # ── users ──────────────────────────────────────────────────────
    op.create_table(
        "users",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("firebase_uid", sa.String(128), nullable=False),
        sa.Column("email", sa.String(320), nullable=False),
        sa.Column("display_name", sa.String(100), nullable=False, server_default=""),
        sa.Column("preferences", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("avatar_url", sa.String(500), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("last_active_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("user_id"),
        sa.UniqueConstraint("firebase_uid", name="uq_users_firebase_uid"),
        sa.UniqueConstraint("email", name="uq_users_email"),
    )
    op.create_index("ix_users_firebase_uid", "users", ["firebase_uid"])
    op.create_index("ix_users_email", "users", ["email"])

    # ── stories ────────────────────────────────────────────────────
    op.create_table(
        "stories",
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("title", sa.String(255), nullable=False, server_default=""),
        sa.Column("premise", sa.Text(), nullable=False, server_default=""),
        sa.Column("genre", sa.String(50), nullable=True),
        sa.Column("audience", sa.String(50), nullable=True),
        sa.Column("dialogue_style", sa.String(30), nullable=True),
        sa.Column("model_selection", sa.String(30), nullable=False, server_default="Spotlight"),
        sa.Column("aspect_ratio", sa.String(10), nullable=False, server_default="9:16"),
        sa.Column("language", sa.String(10), nullable=False, server_default="en"),
        sa.Column("status", sa.String(20), nullable=False, server_default="draft"),
        sa.Column("cover_image_url", sa.String(500), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("story_id"),
        sa.ForeignKeyConstraint(["user_id"], ["users.user_id"]),
    )
    op.create_index("ix_stories_user_id", "stories", ["user_id"])

    # ── characters ─────────────────────────────────────────────────
    op.create_table(
        "characters",
        sa.Column("character_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("name", sa.String(100), nullable=False, server_default=""),
        sa.Column("role", sa.String(50), nullable=True),
        sa.Column("visual_attributes", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("voice_attributes", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("personality_traits", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("speech_patterns", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("relationships", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("is_cast_member", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("character_id"),
        sa.ForeignKeyConstraint(["user_id"], ["users.user_id"]),
        sa.ForeignKeyConstraint(["story_id"], ["stories.story_id"]),
    )
    op.create_index("ix_characters_user_id", "characters", ["user_id"])
    op.create_index("ix_characters_story_id", "characters", ["story_id"])

    # ── character_refs ─────────────────────────────────────────────
    op.create_table(
        "character_refs",
        sa.Column("ref_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("character_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("image_url", sa.String(500), nullable=False),
        sa.Column("image_type", sa.String(20), nullable=False, server_default="portrait"),
        sa.Column("generated_by", sa.String(20), nullable=False, server_default="user_uploaded"),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("ref_id"),
        sa.ForeignKeyConstraint(["character_id"], ["characters.character_id"]),
    )
    op.create_index("ix_character_refs_character_id", "character_refs", ["character_id"])

    # ── scenes ─────────────────────────────────────────────────────
    op.create_table(
        "scenes",
        sa.Column("scene_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("index", sa.Integer(), nullable=False),
        sa.Column("title", sa.String(255), nullable=True),
        sa.Column("setting", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("mood", sa.String(100), nullable=True),
        sa.Column("characters_present", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("primary_speaker", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("primary_listener", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("dialogue_script", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("actions", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("transition_in", sa.String(50), nullable=True),
        sa.Column("transition_out", sa.String(50), nullable=True),
        sa.Column("estimated_duration_sec", sa.Integer(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("scene_id"),
        sa.ForeignKeyConstraint(["story_id"], ["stories.story_id"]),
        sa.UniqueConstraint("story_id", "index", name="uq_scene_index_per_story"),
    )
    op.create_index("ix_scenes_story_id", "scenes", ["story_id"])

    # ── model_providers ────────────────────────────────────────────
    op.create_table(
        "model_providers",
        sa.Column("provider_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("model_label", sa.String(50), nullable=False),
        sa.Column("provider_name", sa.String(50), nullable=False),
        sa.Column("provider_model_id", sa.String(100), nullable=True),
        sa.Column("capabilities", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("capability_descriptors", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("adapter_config", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("fallback_provider_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.text("true")),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("provider_id"),
        sa.ForeignKeyConstraint(
            ["fallback_provider_id"], ["model_providers.provider_id"]
        ),
        sa.UniqueConstraint("model_label", name="uq_model_providers_label"),
    )
    op.create_index(
        "ix_model_providers_model_label", "model_providers", ["model_label"]
    )


def downgrade() -> None:
    op.drop_table("model_providers")
    op.drop_table("scenes")
    op.drop_table("character_refs")
    op.drop_table("characters")
    op.drop_table("stories")
    op.drop_table("users")
