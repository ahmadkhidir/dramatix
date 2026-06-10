"""Generation API endpoints — initiate and monitor story generation.

Routes:
  POST   /api/v1/generation/stories/{story_id}/start    — start generation
  GET    /api/v1/generation/stories/{story_id}/progress  — get progress
  POST   /api/v1/generation/stories/{story_id}/cancel    — cancel generation

Slash commands for the Flutter client and worker integration.
For Slice 1.8 (Stage 1), generation processes Stage 1 image creation
synchronously. Stage 2 (video) arrives in Slice 1.9.

See docs/Dramatix/features.md F-007, F-010.
"""

import uuid

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.database import get_db
from app.dependencies.auth import get_current_user
from app.services.generation_service import GenerationService

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class StartGenerationResponse(BaseModel):
    """Response after initiating story generation."""

    story_id: uuid.UUID
    message: str
    total_segments: int
    status: str


class ProgressResponse(BaseModel):
    """Current generation progress for a story."""

    story_id: str
    status: str
    segments: list[dict]
    total_segments: int
    completed_segments: int


class CancelResponse(BaseModel):
    """Response after cancelling generation."""

    story_id: uuid.UUID
    message: str
    status: str


class ProgressSegment(BaseModel):
    """Single segment in the progress response."""

    segment_id: str
    index: int
    scene_title: str
    status: str
    thumbnail_url: str | None = None
    image_url: str | None = None
    stage1_retry_count: int = 0


class SegmentStage1Request(BaseModel):
    """Request to process Stage 1 for a specific segment."""

    segment_id: uuid.UUID = Field(description="Segment UUID to process")
    attempt: int = Field(default=0, ge=0, le=3, description="Attempt number")


class SceneGenerationResponse(BaseModel):
    """Response after initiating per-scene generation."""

    scene_id: uuid.UUID
    story_id: uuid.UUID
    segment_id: uuid.UUID | None = None
    message: str
    progress: dict


# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------


def _get_user_id(token: dict) -> uuid.UUID:
    """Extract a deterministic user UUID from the Firebase token."""
    firebase_uid = token["uid"]
    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    return uuid.uuid5(namespace, firebase_uid)


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


@router.post(
    "/generation/stories/{story_id}/start",
    response_model=StartGenerationResponse,
    status_code=status.HTTP_202_ACCEPTED,
    summary="Start story generation",
)
async def start_generation(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Initiate generation for all scenes in a story.

    Creates segments from scenes, initializes continuity state,
    and processes Stage 1 for each segment synchronously (MVP).
    The frontend polls GET /progress for status updates.

    For production scaling, individual segment jobs are enqueued
    to SQS and processed by worker Lambdas.
    """
    _ = _get_user_id(token)  # validate auth (user_id used in future slices for ownership checks)
    service = GenerationService(db)

    try:
        # Create segments and initialize continuity
        segments = await service.generate_story(story_id)

        # Process Stage 1 for each segment sequentially (MVP)
        for seg in segments:
            await service.process_stage1(seg.segment_id, attempt=0)

        # Get final progress
        progress = await service.get_progress(story_id)

        return StartGenerationResponse(
            story_id=story_id,
            message="Story generation initiated",
            total_segments=progress["total_segments"],
            status=progress["status"],
        )

    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=str(e),
        )


@router.get(
    "/generation/stories/{story_id}/progress",
    response_model=ProgressResponse,
    summary="Get generation progress",
)
async def get_generation_progress(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Get the current generation progress for a story.

    Returns each segment's status, thumbnails, and retry counts.
    The frontend polls this endpoint to update the Generation
    Progress screen in real-time.
    """
    _ = _get_user_id(token)  # validate auth
    service = GenerationService(db)

    progress = await service.get_progress(story_id)
    return ProgressResponse(**progress)


@router.post(
    "/generation/stories/{story_id}/cancel",
    response_model=CancelResponse,
    summary="Cancel generation",
)
async def cancel_generation(
    story_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Cancel an in-progress generation.

    Marks pending and running segments as failed. Completed segments
    are preserved. Already consumed credits are not refunded.
    """
    _ = _get_user_id(token)  # validate auth
    service = GenerationService(db)

    cancelled = await service.cancel_generation(story_id)
    if not cancelled:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )

    return CancelResponse(
        story_id=story_id,
        message="Generation cancelled",
        status="failed",
    )


@router.post(
    "/generation/scenes/{scene_id}/start",
    response_model=SceneGenerationResponse,
    status_code=status.HTTP_202_ACCEPTED,
    summary="Start generation for a single scene",
)
async def start_scene_generation(
    scene_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Initiate Stage 1 image generation for a single scene.

    Creates a segment for the scene (if one does not already exist)
    and processes Stage 1 image generation. Returns the generation
    progress so the client can poll or show inline progress.

    For production, individual jobs are enqueued to SQS and
    processed by worker Lambdas. For MVP dev, this endpoint
    calls the generation service synchronously.
    """
    _ = _get_user_id(token)
    service = GenerationService(db)

    try:
        progress = await service.generate_scene(scene_id)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=str(e),
        )
    except RuntimeError as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=str(e),
        )

    return SceneGenerationResponse(
        scene_id=scene_id,
        story_id=progress.get("story_id", uuid.UUID(int=0)),
        segment_id=progress.get("segment_id"),
        message="Scene generation initiated",
        progress=progress,
    )


@router.post(
    "/generation/segments/{segment_id}/stage1",
    status_code=status.HTTP_200_OK,
    summary="Process Stage 1 for a segment (worker endpoint)",
)
async def process_segment_stage1(
    segment_id: uuid.UUID,
    body: SegmentStage1Request = SegmentStage1Request(
        segment_id=uuid.UUID("00000000-0000-0000-0000-000000000000"),
        attempt=0,
    ),
    db: AsyncSession = Depends(get_db),
):
    """Process Stage 1 image generation for a specific segment.

    This is the worker endpoint — called by SQS Lambda or Celery tasks
    to process individual generation jobs. Not directly called by
    the Flutter client.

    For local dev, this endpoint provides an HTTP-equivalent to
    Celery task processing, enabling synchronous generation flows.
    """
    service = GenerationService(db)

    try:
        scene_image = await service.process_stage1(
            segment_id,
            attempt=body.attempt,
        )

        if scene_image is not None:
            return {
                "success": True,
                "image_id": str(scene_image.image_id),
                "image_url": scene_image.image_url,
                "thumbnail_url": scene_image.thumbnail_url,
            }
        else:
            return {
                "success": False,
                "message": "Stage 1 generation returned no result — retry may be needed",
            }
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=str(e),
        )
    except RuntimeError as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=str(e),
        )
