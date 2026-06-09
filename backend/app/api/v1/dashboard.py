"""Dashboard aggregation endpoint.

Returns a consolidated view of the user's workspace:
  - Recent stories (last 5)
  - Story count
  - Credit balance (placeholder until Slice 1.15)
  - Quick-start templates

Route:
  GET /api/v1/dashboard
"""

import uuid
from typing import Optional

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlmodel.ext.asyncio.session import AsyncSession

from app.database import get_db
from app.dependencies.auth import get_current_user
from app.services.storage import build_cover_public_url
from app.services.story_service import StoryService

router = APIRouter()


# ---------------------------------------------------------------------------
# Schemas
# ---------------------------------------------------------------------------


class TemplateCard(BaseModel):
    """A quick-start template card shown on the dashboard."""

    id: str
    title: str
    genre: str
    cast_count: int
    scene_count: int
    estimated_credits: int
    cover_emoji: str


class RecentStory(BaseModel):
    """A lightweight story summary for the dashboard."""

    story_id: uuid.UUID
    title: str
    status: str
    updated_at: str
    cover_image_url: Optional[str] = None


class DashboardResponse(BaseModel):
    """Aggregated dashboard data."""

    display_name: str
    credit_balance: int
    story_count: int
    recent_stories: list[RecentStory]
    templates: list[TemplateCard]


# ---------------------------------------------------------------------------
# Static templates (will be dynamic in Slice 1.14)
# ---------------------------------------------------------------------------

BUILTIN_TEMPLATES = [
    TemplateCard(
        id="tpl-cafe",
        title="Two Friends at a Café",
        genre="Drama",
        cast_count=2,
        scene_count=1,
        estimated_credits=1,
        cover_emoji="☕",
    ),
    TemplateCard(
        id="tpl-detective",
        title="Detective Interrogates",
        genre="Mystery",
        cast_count=2,
        scene_count=1,
        estimated_credits=1,
        cover_emoji="🔍",
    ),
    TemplateCard(
        id="tpl-bedtime",
        title="Bedtime Adventure",
        genre="Kids",
        cast_count=2,
        scene_count=1,
        estimated_credits=1,
        cover_emoji="🌙",
    ),
    TemplateCard(
        id="tpl-breakup",
        title="The Breakup",
        genre="Romance",
        cast_count=2,
        scene_count=1,
        estimated_credits=1,
        cover_emoji="💔",
    ),
    TemplateCard(
        id="tpl-alien",
        title="First Contact",
        genre="Sci-Fi",
        cast_count=2,
        scene_count=1,
        estimated_credits=1,
        cover_emoji="👽",
    ),
    TemplateCard(
        id="tpl-pitch",
        title="The Pitch Meeting",
        genre="Comedy",
        cast_count=2,
        scene_count=1,
        estimated_credits=1,
        cover_emoji="💼",
    ),
]


# ---------------------------------------------------------------------------
# Endpoint
# ---------------------------------------------------------------------------


# Helper: derive internal user UUID from Firebase token
def _get_user_id(token: dict) -> uuid.UUID:
    firebase_uid = token["uid"]
    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    return uuid.uuid5(namespace, firebase_uid)


@router.get(
    "/dashboard",
    response_model=DashboardResponse,
    summary="Get dashboard data",
)
async def get_dashboard(
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Return aggregated dashboard data for the authenticated user."""
    user_id = _get_user_id(token)
    service = StoryService(db)

    # Fetch data in parallel (would be concurrent with real DB, sequential here)
    recent = await service.get_recent_by_user(user_id, limit=5)
    total = await service.count_by_user(user_id)

    # Resolve cover URLs with auto-fallback to first scene image
    story_ids = [s.story_id for s in recent]
    cover_map = await service.resolve_cover_urls(story_ids)

    display_name = token.get("name", token.get("email", "Director"))

    return DashboardResponse(
        display_name=display_name,
        credit_balance=3,  # Hardcoded until Slice 1.15 credit system
        story_count=total,
        recent_stories=[
            RecentStory(
                story_id=s.story_id,
                title=s.title,
                status=s.status,
                updated_at=s.updated_at.isoformat(),
                cover_image_url=build_cover_public_url(
                    s.cover_image_url or cover_map.get(s.story_id)
                ),
            )
            for s in recent
        ],
        templates=BUILTIN_TEMPLATES,
    )
