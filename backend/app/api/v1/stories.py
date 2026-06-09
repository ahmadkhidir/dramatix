"""Story API endpoints — CRUD for story projects.

Routes:
  POST   /api/v1/stories                     — create new story
  GET    /api/v1/stories                     — list user's stories
  GET    /api/v1/stories/{id}                — get story by ID
  PATCH  /api/v1/stories/{id}                — update story
  DELETE /api/v1/stories/{id}                — soft-delete story
  POST   /api/v1/stories/{id}/duplicate       — duplicate story
  POST   /api/v1/stories/{id}/cover/upload    — upload cover image
  POST   /api/v1/stories/{id}/cover/generate  — AI-generate cover image
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.gemini_adapter import GeminiAdapter
from app.database import get_db
from app.dependencies.auth import get_current_user
from app.services.storage import StorageError, build_cover_public_url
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
    cover_image_url: Optional[str] = Field(default=None, max_length=500)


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
        """Build response from a Story ORM object.

        The cover_image_url field in the database stores an object key
        (e.g. "covers/<uuid>.png") for new records, or a legacy absolute
        URL. This method converts it to a full public URL using the
        current config so domain/storage changes propagate instantly.
        """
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
            cover_image_url=build_cover_public_url(story.cover_image_url),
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

    # Resolve cover URLs with auto-fallback to first scene image.
    # Only resolve for stories that don't already have a cover.
    missing_ids = [s.story_id for s in stories if not s.cover_image_url]
    cover_map = await service.resolve_cover_urls(missing_ids) if missing_ids else {}

    items: list[StoryResponse] = []
    for s in stories:
        effective_cover = s.cover_image_url or cover_map.get(s.story_id, "")
        items.append(StoryResponse(
            story_id=s.story_id,
            user_id=s.user_id,
            title=s.title,
            premise=s.premise,
            genre=s.genre,
            audience=s.audience,
            dialogue_style=s.dialogue_style,
            model_selection=s.model_selection,
            aspect_ratio=s.aspect_ratio,
            language=s.language,
            status=s.status,
            cover_image_url=build_cover_public_url(effective_cover),
            created_at=s.created_at,
            updated_at=s.updated_at,
        ))

    return StoryListResponse(
        items=items,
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

    # Resolve cover URL with auto-fallback to first scene image
    if not story.cover_image_url:
        cover_map = await service.resolve_cover_urls([story.story_id])
        effective_cover = cover_map.get(story.story_id, "")
        return StoryResponse(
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
            cover_image_url=build_cover_public_url(effective_cover),
            created_at=story.created_at,
            updated_at=story.updated_at,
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


# ---------------------------------------------------------------------------
# Cover image endpoints
# ---------------------------------------------------------------------------


@router.post(
    "/stories/{story_id}/cover/upload",
    response_model=StoryResponse,
    summary="Upload cover image",
)
async def upload_cover_image(
    story_id: uuid.UUID,
    file: UploadFile = File(..., description="Cover image file (PNG, JPG, JPEG, WebP, max 10MB)"),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Upload a cover image for a story.

    The image is stored in R2/MinIO and the story's cover_image_url
    is updated. Accepted formats: PNG, JPG, JPEG, WebP. Maximum size: 10 MB.
    """
    user_id = _get_user_id(token)
    service = StoryService(db)

    if file.filename is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="File must have a filename.",
        )

    # Extract extension from filename
    file_extension = "." + file.filename.rsplit(".", 1)[-1].lower() if "." in file.filename else ""

    # Read file content
    file_content = await file.read()

    try:
        story = await service.upload_cover_image(
            story_id=story_id,
            user_id=user_id,
            file_content=file_content,
            file_extension=file_extension,
        )
    except StorageError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )

    return StoryResponse.from_orm(story)


@router.post(
    "/stories/{story_id}/cover/generate",
    response_model=StoryResponse,
    summary="Generate cover image via AI",
)
async def generate_cover_image(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Auto-generate a cinematic cover image from the story premise and genre.

    Uses the Gemini image model to create a cover still. This feature
    will be refined in Slice 1.8 when the full image generation pipeline
    is available. Estimated cost: 0.5 credits.
    """
    user_id = _get_user_id(token)
    service = StoryService(db)

    # Attempt to use Gemini adapter for generation
    gemini_adapter = GeminiAdapter()

    story = await service.generate_cover_image(
        story_id=story_id,
        user_id=user_id,
        gemini_adapter=gemini_adapter,
    )

    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )

    return StoryResponse.from_orm(story)
