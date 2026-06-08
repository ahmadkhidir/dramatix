"""Add generation_jobs and scene_images tables (Slice 1.8 — Stage 1).

GenerationJob tracks each generation attempt — one per stage per attempt.
Records model, provider, prompt, timing, cost, and result.

SceneImage stores Stage 1 output — the generated scene image that serves
as the primary visual anchor for Stage 2 video generation.

Revision ID: 0003
Revises: 0002
Create Date: 2026-06-08
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

# revision identifiers, used by Alembic.
revision: str = "0003"
down_revision: Union[str, None] = "0002"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # ── generation_jobs ──────────────────────────────────────────────
    op.create_table(
        "generation_jobs",
        sa.Column("job_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("segment_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("stage", sa.String(10), nullable=False, server_default="stage1"),
        sa.Column("model_label", sa.String(30), nullable=False, server_default="Spotlight"),
        sa.Column("provider", sa.String(50), nullable=False, server_default=""),
        sa.Column("provider_model_id", sa.String(100), nullable=True),
        sa.Column("status", sa.String(15), nullable=False, server_default="queued"),
        sa.Column("attempt", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("parameters", sa.JSON(), nullable=False, server_default=sa.text("'{}'")),
        sa.Column("result", sa.JSON(), nullable=True),
        sa.Column("error", sa.Text(), nullable=True),
        sa.Column("cost_estimate", sa.Float(), nullable=True),
        sa.Column("requested_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.PrimaryKeyConstraint("job_id"),
        sa.ForeignKeyConstraint(["segment_id"], ["segments.segment_id"]),
        sa.ForeignKeyConstraint(["story_id"], ["stories.story_id"]),
    )
    op.create_index("ix_generation_jobs_segment_id", "generation_jobs", ["segment_id"])
    op.create_index("ix_generation_jobs_story_id", "generation_jobs", ["story_id"])

    # ── scene_images ─────────────────────────────────────────────────
    op.create_table(
        "scene_images",
        sa.Column("image_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("segment_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("story_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("image_url", sa.String(500), nullable=False, server_default=""),
        sa.Column("thumbnail_url", sa.String(500), nullable=True),
        sa.Column("width", sa.Integer(), nullable=True),
        sa.Column("height", sa.Integer(), nullable=True),
        sa.Column("model_used", sa.String(30), nullable=False, server_default="Spotlight"),
        sa.Column("provider_used", sa.String(50), nullable=False, server_default=""),
        sa.Column("prompt_used", sa.Text(), nullable=True),
        sa.Column("generation_time_ms", sa.Integer(), nullable=True),
        sa.Column("generated_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("image_id"),
        sa.ForeignKeyConstraint(["segment_id"], ["segments.segment_id"]),
        sa.ForeignKeyConstraint(["story_id"], ["stories.story_id"]),
    )
    op.create_index("ix_scene_images_segment_id", "scene_images", ["segment_id"])
    op.create_index("ix_scene_images_story_id", "scene_images", ["story_id"])


def downgrade() -> None:
    op.drop_table("scene_images")
    op.drop_table("generation_jobs")
