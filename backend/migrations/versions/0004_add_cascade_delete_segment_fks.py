"""Add ON DELETE CASCADE to segment-related foreign keys (Slice 1.5 fix).

Without CASCADE, deleting a scene that has an associated Segment would
fail with a ForeignKeyViolation.  The service layer already handles
cascading manually, but DB-level CASCADE provides a safety net and
simplifies future operations.

Three FKs are updated:
  segments.scene_id    → scenes.scene_id        (CASCADE)
  generation_jobs.segment_id → segments.segment_id  (CASCADE)
  scene_images.segment_id    → segments.segment_id  (CASCADE)

Revision ID: 0004
Revises: 0003
Create Date: 2026-06-09
"""

from typing import Sequence, Union

from alembic import op


# revision identifiers, used by Alembic.
revision: str = "0004"
down_revision: Union[str, None] = "0003"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # 1. segments.scene_id → CASCADE
    op.drop_constraint(
        "segments_scene_id_fkey", "segments", type_="foreignkey"
    )
    op.create_foreign_key(
        "segments_scene_id_fkey",
        "segments",
        "scenes",
        ["scene_id"],
        ["scene_id"],
        ondelete="CASCADE",
    )

    # 2. generation_jobs.segment_id → CASCADE
    op.drop_constraint(
        "generation_jobs_segment_id_fkey",
        "generation_jobs",
        type_="foreignkey",
    )
    op.create_foreign_key(
        "generation_jobs_segment_id_fkey",
        "generation_jobs",
        "segments",
        ["segment_id"],
        ["segment_id"],
        ondelete="CASCADE",
    )

    # 3. scene_images.segment_id → CASCADE
    op.drop_constraint(
        "scene_images_segment_id_fkey",
        "scene_images",
        type_="foreignkey",
    )
    op.create_foreign_key(
        "scene_images_segment_id_fkey",
        "scene_images",
        "segments",
        ["segment_id"],
        ["segment_id"],
        ondelete="CASCADE",
    )


def downgrade() -> None:
    # Revert 3
    op.drop_constraint(
        "scene_images_segment_id_fkey", "scene_images", type_="foreignkey"
    )
    op.create_foreign_key(
        "scene_images_segment_id_fkey",
        "scene_images",
        "segments",
        ["segment_id"],
        ["segment_id"],
    )

    # Revert 2
    op.drop_constraint(
        "generation_jobs_segment_id_fkey",
        "generation_jobs",
        type_="foreignkey",
    )
    op.create_foreign_key(
        "generation_jobs_segment_id_fkey",
        "generation_jobs",
        "segments",
        ["segment_id"],
        ["segment_id"],
    )

    # Revert 1
    op.drop_constraint(
        "segments_scene_id_fkey", "segments", type_="foreignkey"
    )
    op.create_foreign_key(
        "segments_scene_id_fkey",
        "segments",
        "scenes",
        ["scene_id"],
        ["scene_id"],
    )
