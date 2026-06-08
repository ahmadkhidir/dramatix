"""Add continuity_states and segments tables (Slice 1.7 — Prompt Engine).

ContinuityState tracks the bridge between generated segments: last scene
image, emotional state, character states, plot summary. One per story.

Segment tracks generation pipeline units: one per scene. Stores stage1
and stage2 prompt data as JSONB.

Revision ID: 0002
Revises: 0001
Create Date: 2026-06-08
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

# revision identifiers, used by Alembic.
revision: str = "0002"
down_revision: Union[str, None] = "0001"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # ── continuity_states ───────────────────────────────────────────
    op.create_table(
        "continuity_states",
        sa.Column("state_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("last_segment_index", sa.Integer(), nullable=False, server_default="-1"),
        sa.Column("last_scene_image_url", sa.String(500), nullable=True),
        sa.Column("last_scene_image_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("emotional_state", sa.String(100), nullable=True),
        sa.Column("last_speaker", sa.String(100), nullable=True),
        sa.Column("last_action", sa.Text(), nullable=True),
        sa.Column("next_scene_hint", sa.Text(), nullable=True),
        sa.Column("character_states", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("emotional_timeline", sa.JSON(), nullable=False, server_default=sa.text("'[]'")),
        sa.Column("plot_summary", sa.Text(), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("state_id"),
        sa.ForeignKeyConstraint(["story_id"], ["stories.story_id"]),
        sa.UniqueConstraint("story_id", name="uq_continuity_state_story_id"),
    )
    op.create_index("ix_continuity_states_story_id", "continuity_states", ["story_id"])

    # ── segments ────────────────────────────────────────────────────
    op.create_table(
        "segments",
        sa.Column("segment_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("scene_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("index", sa.Integer(), nullable=False),
        sa.Column("stage1_prompt", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("stage2_prompt", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("status", sa.String(20), nullable=False, server_default="pending"),
        sa.Column("stage1_retry_count", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("stage2_retry_count", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("segment_id"),
        sa.ForeignKeyConstraint(["story_id"], ["stories.story_id"]),
        sa.ForeignKeyConstraint(["scene_id"], ["scenes.scene_id"]),
        sa.UniqueConstraint("story_id", "index", name="uq_segment_index_per_story"),
    )
    op.create_index("ix_segments_story_id", "segments", ["story_id"])
    op.create_index("ix_segments_scene_id", "segments", ["scene_id"])


def downgrade() -> None:
    op.drop_table("segments")
    op.drop_table("continuity_states")
