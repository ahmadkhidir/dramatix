"""Scene API endpoints — CRUD and orchestration for story scenes.

Routes:
  POST   /api/v1/scenes              — create new scene
  GET    /api/v1/scenes              — list scenes (by story_id)
  GET    /api/v1/scenes/{id}         — get scene by ID
  PATCH  /api/v1/scenes/{id}         — update scene
  DELETE /api/v1/scenes/{id}         — delete scene (re-indexes)
  PUT    /api/v1/scenes/reorder      — reorder scenes
  POST   /api/v1/scenes/{id}/split   — split a scene into two
  POST   /api/v1/scenes/merge        — merge adjacent scenes
  POST   /api/v1/scenes/auto-plan    — auto-generate scene plan from premise
  GET    /api/v1/scenes/validate     — check if scenes are valid to proceed
  POST   /api/v1/scenes/{id}/voice-preview — TTS voice preview (stub)
"""

import uuid
from datetime import datetime
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.gemini_adapter import GeminiAdapter
from app.database import get_db
from app.dependencies.auth import get_current_user
from app.services.scene_planner import ScenePlanner
from app.services.story_service import StoryService

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class SceneCreateRequest(BaseModel):
    """Fields for creating a new scene."""

    story_id: uuid.UUID = Field(description="Parent story UUID")
    title: Optional[str] = Field(default=None, max_length=255)
    setting: Optional[dict] = Field(default=None, description="Location, time, atmosphere")
    mood: Optional[str] = Field(default=None, max_length=100)
    characters_present: Optional[list] = Field(
        default=None,
        description="List of character UUIDs (as strings) appearing in this scene",
    )
    primary_speaker: Optional[uuid.UUID] = Field(default=None)
    primary_listener: Optional[uuid.UUID] = Field(default=None)
    transition_in: Optional[str] = Field(default=None, max_length=50)
    transition_out: Optional[str] = Field(default=None, max_length=50)
    actions: Optional[list] = Field(default=None)


class SceneUpdateRequest(BaseModel):
    """Fields for updating a scene. Only provided fields are changed."""

    title: Optional[str] = Field(default=None, max_length=255)
    setting: Optional[dict] = None
    mood: Optional[str] = Field(default=None, max_length=100)
    characters_present: Optional[list] = None
    primary_speaker: Optional[uuid.UUID] = None
    primary_listener: Optional[uuid.UUID] = None
    transition_in: Optional[str] = Field(default=None, max_length=50)
    transition_out: Optional[str] = Field(default=None, max_length=50)
    actions: Optional[list] = None
    dialogue_script: Optional[list] = Field(
        default=None,
        description=(
            "Ordered dialogue lines: [{speaker_id, line_text, emotion, "
            "pause_before_ms, pause_after_ms, intensity}, ...]"
        ),
    )
    estimated_duration_sec: Optional[int] = Field(
        default=None,
        description="Estimated scene duration based on dialogue and pacing",
    )


class SceneResponse(BaseModel):
    """Public scene representation."""

    scene_id: uuid.UUID
    story_id: uuid.UUID
    index: int
    title: Optional[str] = None
    setting: dict = Field(default_factory=dict)
    mood: Optional[str] = None
    characters_present: list = Field(default_factory=list)
    primary_speaker: Optional[uuid.UUID] = None
    primary_listener: Optional[uuid.UUID] = None
    dialogue_script: list = Field(default_factory=list)
    actions: list = Field(default_factory=list)
    transition_in: Optional[str] = None
    transition_out: Optional[str] = None
    estimated_duration_sec: Optional[int] = None
    created_at: datetime
    updated_at: datetime

    @classmethod
    def from_orm(cls, scene) -> "SceneResponse":
        """Build response from a Scene ORM object."""
        return cls(
            scene_id=scene.scene_id,
            story_id=scene.story_id,
            index=scene.index,
            title=scene.title,
            setting=scene.setting,
            mood=scene.mood,
            characters_present=scene.characters_present,
            primary_speaker=scene.primary_speaker,
            primary_listener=scene.primary_listener,
            dialogue_script=scene.dialogue_script,
            actions=scene.actions,
            transition_in=scene.transition_in,
            transition_out=scene.transition_out,
            estimated_duration_sec=scene.estimated_duration_sec,
            created_at=scene.created_at,
            updated_at=scene.updated_at,
        )


class SceneListResponse(BaseModel):
    """List of scenes for a story."""

    items: list[SceneResponse]
    total: int
    story_id: uuid.UUID


class DeleteSceneResponse(BaseModel):
    """Confirmation of scene deletion."""

    message: str
    scene_id: uuid.UUID


class ReorderRequest(BaseModel):
    """Request to reorder scenes in a story."""

    story_id: uuid.UUID = Field(description="Parent story UUID")
    scene_order: list[uuid.UUID] = Field(
        description="Ordered list of scene UUIDs for the new order"
    )


class SplitRequest(BaseModel):
    """Request to split a scene."""

    split_after_character_id: Optional[uuid.UUID] = Field(
        default=None,
        description="Character whose last line marks the split point",
    )
    new_title: Optional[str] = Field(default=None, max_length=255)
    new_setting: Optional[dict] = None
    new_mood: Optional[str] = Field(default=None, max_length=100)


class MergeRequest(BaseModel):
    """Request to merge adjacent scenes."""

    scene_ids: list[uuid.UUID] = Field(
        description="Scene UUIDs to merge (must be 2+ and consecutive)",
        min_length=2,
    )
    merged_title: Optional[str] = Field(default=None, max_length=255)


class AutoPlanRequest(BaseModel):
    """Request to auto-generate a scene plan from a premise."""

    story_id: uuid.UUID = Field(description="Parent story UUID")
    premise: str = Field(description="Story premise text to segment into scenes")
    character_ids: list[uuid.UUID] = Field(
        default_factory=list,
        description="UUIDs of characters available in the story — names are "
        "resolved by the backend before building the AI prompt.",
    )
    genre: Optional[str] = Field(default=None, max_length=50)


class SplitResponse(BaseModel):
    """Response containing both scenes after a split."""

    original: SceneResponse
    new_scene: SceneResponse


class ValidateResponse(BaseModel):
    """Validation check result."""

    valid: bool
    reason: str = ""


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


async def _get_user_id(token: dict) -> uuid.UUID:
    """Extract user UUID from Firebase token (same helper used across v1)."""
    firebase_uid = token["uid"]
    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    return uuid.uuid5(namespace, firebase_uid)


async def _verify_story_owner(
    story_id: uuid.UUID, user_id: uuid.UUID, db: AsyncSession
) -> None:
    """Verify the authenticated user owns the story.

    Raises:
        HTTPException 403: If the user doesn't own the story.
        HTTPException 404: If the story doesn't exist.
    """
    story_service = StoryService(db)
    story = await story_service.get_by_id(story_id, user_id=user_id)
    if story is None:
        # Check if story exists at all (distinguish 404 vs 403)
        story_no_scope = await story_service.get_by_id(story_id)
        if story_no_scope is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Story not found",
            )
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You do not own this story",
        )


def _get_scene_planner(db: AsyncSession) -> ScenePlanner:
    """Create a ScenePlanner with the Gemini text adapter.

    In Phase 2, the ModelRouter will handle transparent adapter selection.
    For MVP, Gemini is the only text-capable adapter.
    """
    return ScenePlanner(session=db, text_adapter=GeminiAdapter())


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


@router.post(
    "/scenes",
    response_model=SceneResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a new scene",
)
async def create_scene(
    body: SceneCreateRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Create a new scene in a story. Appended at the end.

    Validates that characters_present are in the story's cast.
    Enforces free tier max 5 scenes per story.
    """
    user_id = await _get_user_id(token)
    await _verify_story_owner(body.story_id, user_id, db)

    planner = _get_scene_planner(db)
    try:
        scene = await planner.create(
            story_id=body.story_id,
            title=body.title,
            setting=body.setting,
            mood=body.mood,
            characters_present=body.characters_present,
            primary_speaker=body.primary_speaker,
            primary_listener=body.primary_listener,
            transition_in=body.transition_in,
            transition_out=body.transition_out,
            actions=body.actions,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return SceneResponse.from_orm(scene)


@router.get(
    "/scenes",
    response_model=SceneListResponse,
    summary="List scenes for a story",
)
async def list_scenes(
    story_id: uuid.UUID = Query(description="Parent story UUID"),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """List all scenes for a story, ordered by index."""
    user_id = await _get_user_id(token)
    await _verify_story_owner(story_id, user_id, db)

    planner = ScenePlanner(session=db)
    scenes = await planner.list_by_story(story_id)

    return SceneListResponse(
        items=[SceneResponse.from_orm(s) for s in scenes],
        total=len(scenes),
        story_id=story_id,
    )


@router.get(
    "/scenes/validate",
    response_model=ValidateResponse,
    summary="Check if scenes are valid to proceed",
)
async def validate_scenes(
    story_id: uuid.UUID = Query(description="Parent story UUID"),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Check if a story's scenes are valid to proceed to dialogue editing.

    Returns valid=True and an empty reason if OK, or valid=False with
    an explanation of what's missing.
    """
    user_id = await _get_user_id(token)
    await _verify_story_owner(story_id, user_id, db)

    planner = ScenePlanner(session=db)
    valid, reason = await planner.is_valid_for_proceed(story_id)
    return ValidateResponse(valid=valid, reason=reason)


@router.get(
    "/scenes/{scene_id}",
    response_model=SceneResponse,
    summary="Get scene by ID",
)
async def get_scene(
    scene_id: uuid.UUID,
    story_id: Optional[uuid.UUID] = Query(default=None, description="Filter by story"),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Get a single scene by ID."""
    user_id = await _get_user_id(token)

    planner = ScenePlanner(session=db)
    scene = await planner.get_by_id(scene_id, story_id=story_id)
    if scene is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found",
        )

    # Verify ownership via story
    await _verify_story_owner(scene.story_id, user_id, db)

    return SceneResponse.from_orm(scene)


@router.patch(
    "/scenes/{scene_id}",
    response_model=SceneResponse,
    summary="Update scene",
)
async def update_scene(
    scene_id: uuid.UUID,
    body: SceneUpdateRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Update a scene's fields. Only provided fields are changed."""
    user_id = await _get_user_id(token)

    planner = ScenePlanner(session=db)

    # Verify the scene exists and user owns its story
    scene = await planner.get_by_id(scene_id)
    if scene is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found",
        )
    await _verify_story_owner(scene.story_id, user_id, db)

    update_fields = body.model_dump(exclude_unset=True)
    if not update_fields:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No fields to update",
        )

    # Auto-calculate estimated duration when dialogue is saved but
    # the caller didn't provide one.
    if (
        "dialogue_script" in update_fields
        and "estimated_duration_sec" not in update_fields
    ):
        update_fields["estimated_duration_sec"] = (
            ScenePlanner.estimate_duration(update_fields["dialogue_script"])
        )

    try:
        scene = await planner.update(scene_id, **update_fields)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return SceneResponse.from_orm(scene)


@router.delete(
    "/scenes/{scene_id}",
    response_model=DeleteSceneResponse,
    summary="Delete scene",
)
async def delete_scene(
    scene_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Delete a scene and re-index remaining scenes.

    Cannot delete the last scene (min 1 scene required).
    """
    user_id = await _get_user_id(token)

    planner = ScenePlanner(session=db)

    # Verify the scene exists and user owns its story
    scene = await planner.get_by_id(scene_id)
    if scene is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found",
        )
    await _verify_story_owner(scene.story_id, user_id, db)

    try:
        deleted = await planner.delete(scene_id)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found",
        )

    return DeleteSceneResponse(
        message="Scene deleted successfully",
        scene_id=scene_id,
    )


@router.put(
    "/scenes/reorder",
    response_model=SceneListResponse,
    summary="Reorder scenes",
)
async def reorder_scenes(
    body: ReorderRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Reorder scenes by providing the new scene ID order.

    All scenes in the story must be included exactly once.
    """
    user_id = await _get_user_id(token)
    await _verify_story_owner(body.story_id, user_id, db)

    planner = ScenePlanner(session=db)
    try:
        scenes = await planner.reorder(body.story_id, body.scene_order)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return SceneListResponse(
        items=[SceneResponse.from_orm(s) for s in scenes],
        total=len(scenes),
        story_id=body.story_id,
    )


@router.post(
    "/scenes/{scene_id}/split",
    response_model=SplitResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Split a scene into two",
)
async def split_scene(
    scene_id: uuid.UUID,
    body: SplitRequest = SplitRequest(),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Split a scene into two at the midpoint or at a character's last line.

    The original scene keeps the first portion; a new scene is created
    immediately after it with the remainder of the dialogue.
    """
    user_id = await _get_user_id(token)

    planner = ScenePlanner(session=db)

    # Verify the scene exists and user owns its story
    scene = await planner.get_by_id(scene_id)
    if scene is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found",
        )
    await _verify_story_owner(scene.story_id, user_id, db)

    try:
        original, new_scene = await planner.split(
            scene_id,
            split_after_character_id=body.split_after_character_id,
            new_title=body.new_title,
            new_setting=body.new_setting,
            new_mood=body.new_mood,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return SplitResponse(
        original=SceneResponse.from_orm(original),
        new_scene=SceneResponse.from_orm(new_scene),
    )


@router.post(
    "/scenes/merge",
    response_model=SceneResponse,
    summary="Merge adjacent scenes",
)
async def merge_scenes(
    body: MergeRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Merge two or more consecutive scenes into one.

    Dialogue scripts are concatenated. Settings come from the first scene.
    """
    user_id = await _get_user_id(token)

    planner = ScenePlanner(session=db)

    # Verify ownership of all involved scenes
    story_id = None
    for sid in body.scene_ids:
        scene = await planner.get_by_id(sid)
        if scene is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Scene {sid} not found",
            )
        if story_id is None:
            story_id = scene.story_id
        elif scene.story_id != story_id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="All scenes must belong to the same story",
            )
    await _verify_story_owner(story_id, user_id, db)

    try:
        merged = await planner.merge(
            *body.scene_ids,
            merged_title=body.merged_title,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    if merged is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="One or more scenes not found",
        )

    return SceneResponse.from_orm(merged)


@router.post(
    "/scenes/auto-plan",
    response_model=SceneListResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Auto-generate scene plan from premise",
)
async def auto_plan_scenes(
    body: AutoPlanRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Generate a scene plan automatically from the story premise using AI.

    Requires a story with no existing scenes. Limited to max 5 scenes
    (free tier). Trims to the limit if the AI suggests more.
    """
    user_id = await _get_user_id(token)
    await _verify_story_owner(body.story_id, user_id, db)

    planner = _get_scene_planner(db)
    try:
        scenes = await planner.auto_plan(
            story_id=body.story_id,
            premise=body.premise,
            character_ids=body.character_ids,
            genre=body.genre,
        )
    except RuntimeError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"AI provider error: {e}",
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return SceneListResponse(
        items=[SceneResponse.from_orm(s) for s in scenes],
        total=len(scenes),
        story_id=body.story_id,
    )


# ---------------------------------------------------------------------------
# Voice Preview
# ---------------------------------------------------------------------------


class VoicePreviewRequest(BaseModel):
    """Request a TTS voice preview of a dialogue line."""

    line_text: str = Field(
        min_length=1,
        max_length=2000,
        description="Dialogue text to speak",
    )
    speaker_id: uuid.UUID = Field(description="Character UUID to voice the line")
    emotion: str = Field(
        default="neutral",
        description="Emotional delivery annotation",
    )


class VoicePreviewResponse(BaseModel):
    """Response with a URL to the generated voice preview audio."""

    audio_url: str = Field(description="URL to the preview audio file")
    duration_ms: int = Field(description="Audio duration in milliseconds")
    message: str = Field(
        default="",
        description="Informational message (e.g. provider not yet available)",
    )


@router.post(
    "/scenes/{scene_id}/voice-preview",
    response_model=VoicePreviewResponse,
    summary="Generate TTS voice preview for a dialogue line",
)
async def voice_preview(
    scene_id: uuid.UUID,
    body: VoicePreviewRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Preview how a character's voice will deliver a dialogue line.

    This is a stub in Phase 1. Returns 200 with an informational message
    indicating the TTS provider hasn't been integrated yet. The full
    implementation will call a TTS provider (ElevenLabs or similar),
    cache the audio in R2/MinIO, and return a streaming URL.
    """
    user_id = await _get_user_id(token)

    # Verify scene exists and user owns its story
    planner = ScenePlanner(session=db)
    scene = await planner.get_by_id(scene_id)
    if scene is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found",
        )
    await _verify_story_owner(scene.story_id, user_id, db)

    # Stub: TTS provider not yet integrated. Return a placeholder response.
    return VoicePreviewResponse(
        audio_url="",
        duration_ms=0,
        message=(
            "Voice preview is not yet available. "
            "TTS integration is planned for a future update."
        ),
    )
