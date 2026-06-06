"""Story API endpoints — CRUD for story projects.

Routes:
  POST   /api/v1/stories              — create new story
  GET    /api/v1/stories              — list user's stories
  GET    /api/v1/stories/{id}         — get story by ID
  PATCH  /api/v1/stories/{id}         — update story
  DELETE /api/v1/stories/{id}         — soft-delete story
  POST   /api/v1/stories/{id}/duplicate — duplicate story
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.database import get_db
from app.dependencies.auth import get_current_user
from app.services.story_service import StoryService

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class StoryCreateRequest(BaseModel):
    """Fields for creating a new story."""

    title: str = Field(max_length=255, description="Story title")
    premise: str = Field(default="", description="Story concept")
    genre: Optional[str] = Field(default=None, max_length=50)
    audience: Optional[str] = Field(default=None, max_length=50)
    dialogue_style: Optional[str] = Field(default=None, max_length=30)
    model_selection: str = Field(default="Spotlight", max_length=30)
    aspect_ratio: str = Field(default="9:16", max_length=10)
    language: str = Field(default="en", max_length=10)


class StoryUpdateRequest(BaseModel):
    """Fields for updating a story. Only provided fields are changed."""

    title: Optional[str] = Field(default=None, max_length=255)
    premise: Optional[str] = None
    genre: Optional[str] = Field(default=None, max_length=50)
    audience: Optional[str] = Field(default=None, max_length=50)
    dialogue_style: Optional[str] = Field(default=None, max_length=30)
    model_selection: Optional[str] = Field(default=None, max_length=30)
    aspect_ratio: Optional[str] = Field(default=None, max_length=10)
    language: Optional[str] = Field(default=None, max_length=10)


class StoryResponse(BaseModel):
    """Public story representation."""

    story_id: uuid.UUID
    user_id: uuid.UUID
    title: str
    premise: str
    genre: Optional[str] = None
    audience: Optional[str] = None
    dialogue_style: Optional[str] = None
    model_selection: str
    aspect_ratio: str
    language: str
    status: str
    cover_image_url: Optional[str] = None
    created_at: datetime
    updated_at: datetime

    @classmethod
    def from_orm(cls, story) -> "StoryResponse":
        """Build response from a Story ORM object."""
        return cls(
            story_id=story.story_id,
            user_id=story.user_id,
            title=story.title,
            premise=story.premise,
            genre=story.genre,
            audience=story.audience,
            dialogue_style=story.dialogue_style,
            model_selection=story.model_selection,
            aspect_ratio=story.aspect_ratio,
            language=story.language,
            status=story.status,
            cover_image_url=story.cover_image_url,
            created_at=story.created_at,
            updated_at=story.updated_at,
        )


class StoryListResponse(BaseModel):
    """Paginated list of stories."""

    items: list[StoryResponse]
    total: int
    limit: int
    offset: int


class DeleteStoryResponse(BaseModel):
    """Confirmation of story deletion."""

    message: str
    story_id: uuid.UUID


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


def _get_user_id(token: dict) -> uuid.UUID:
    """Extract the user UUID from a Firebase token.

    In mock mode, returns a fixed UUID. In production, looks up
    the user's internal UUID from the database using Firebase UID.
    """
    # For Slice 1.3, we use a stable UUID derived from the Firebase UID.
    # In Slice 1.2 mock, this is always the same user.
    firebase_uid = token["uid"]
    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    return uuid.uuid5(namespace, firebase_uid)


@router.post(
    "/stories",
    response_model=StoryResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a new story",
)
async def create_story(
    body: StoryCreateRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Create a new story project owned by the authenticated user."""
    user_id = _get_user_id(token)
    service = StoryService(db)
    story = await service.create(
        user_id=user_id,
        title=body.title,
        premise=body.premise,
        genre=body.genre,
        audience=body.audience,
        dialogue_style=body.dialogue_style,
        model_selection=body.model_selection,
        aspect_ratio=body.aspect_ratio,
        language=body.language,
    )
    return StoryResponse.from_orm(story)


@router.get(
    "/stories",
    response_model=StoryListResponse,
    summary="List user's stories",
)
async def list_stories(
    status: Optional[str] = Query(default=None, description="Filter by status"),
    search: Optional[str] = Query(default=None, description="Search in title/premise"),
    sort_by: str = Query(default="updated_at", description="Sort field"),
    sort_desc: bool = Query(default=True, description="Sort descending"),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """List stories for the authenticated user with filters and pagination."""
    user_id = _get_user_id(token)
    service = StoryService(db)
    stories, total = await service.list_by_user(
        user_id=user_id,
        status=status,
        search=search,
        sort_by=sort_by,
        sort_desc=sort_desc,
        limit=limit,
        offset=offset,
    )
    return StoryListResponse(
        items=[StoryResponse.from_orm(s) for s in stories],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.get(
    "/stories/{story_id}",
    response_model=StoryResponse,
    summary="Get story by ID",
)
async def get_story(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Get a single story by ID. Only the owner can access it."""
    user_id = _get_user_id(token)
    service = StoryService(db)
    story = await service.get_by_id(story_id, user_id=user_id)
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )
    return StoryResponse.from_orm(story)


@router.patch(
    "/stories/{story_id}",
    response_model=StoryResponse,
    summary="Update story",
)
async def update_story(
    story_id: uuid.UUID,
    body: StoryUpdateRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Update a story's fields. Only provided fields are changed."""
    user_id = _get_user_id(token)
    service = StoryService(db)

    update_fields = body.model_dump(exclude_unset=True)
    if not update_fields:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No fields to update",
        )

    try:
        story = await service.update(story_id, user_id=user_id, **update_fields)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=str(e),
        )

    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )
    return StoryResponse.from_orm(story)


@router.delete(
    "/stories/{story_id}",
    response_model=DeleteStoryResponse,
    summary="Delete story",
)
async def delete_story(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Soft-delete a story. Cascades to scenes and segments."""
    user_id = _get_user_id(token)
    service = StoryService(db)
    deleted = await service.delete(story_id, user_id=user_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )
    return DeleteStoryResponse(
        message="Story deleted successfully",
        story_id=story_id,
    )


@router.post(
    "/stories/{story_id}/duplicate",
    response_model=StoryResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Duplicate story",
)
async def duplicate_story(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Duplicate a story with a new title. Deep-copies scenes and characters."""
    user_id = _get_user_id(token)
    service = StoryService(db)
    copy = await service.duplicate(story_id, user_id=user_id)
    if copy is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )
    return StoryResponse.from_orm(copy)
