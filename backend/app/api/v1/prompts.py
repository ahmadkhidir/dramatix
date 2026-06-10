"""Prompt API endpoints — preview Stage 1 and Stage 2 prompts.

Routes:
  POST   /api/v1/prompts/preview-stage1  — preview a Stage 1 (image) prompt
  POST   /api/v1/prompts/preview-stage2  — preview a Stage 2 (video) prompt
  GET    /api/v1/prompts/templates       — list available prompt templates

These endpoints assemble and return structured prompts for review
without triggering generation. Used by the Prompt Wizard frontend
to show non-technical users what will be generated.
"""

import uuid
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.database import get_db
from app.dependencies.auth import get_current_user
from app.models.character import Character
from app.models.scene import Scene
from app.services.character_service import CharacterService
from app.services.continuity_state_manager import ContinuityStateManager
from app.services.prompt_builder import PromptBuilder
from app.services.reference_image_manager import ReferenceImageManager
from app.services.scene_planner import ScenePlanner
from app.services.story_service import StoryService

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class PreviewStage1Request(BaseModel):
    """Request to preview a Stage 1 (scene image) prompt."""

    story_id: uuid.UUID = Field(description="Story UUID")
    scene_id: uuid.UUID = Field(description="Scene to generate an image for")
    model_label: str = Field(default="Spotlight", description="Model tier")
    provider: str = Field(default="gemini", description="AI provider")
    template_id: str = Field(default="balanced", description="Prompt template")


class PreviewStage2Request(BaseModel):
    """Request to preview a Stage 2 (video) prompt."""

    story_id: uuid.UUID = Field(description="Story UUID")
    scene_id: uuid.UUID = Field(description="Scene to generate video for")
    model_label: str = Field(default="Spotlight", description="Model tier")
    provider: str = Field(default="gemini", description="AI provider")
    template_id: str = Field(default="balanced", description="Prompt template")
    previous_scene_image_url: Optional[str] = Field(
        default=None,
        description="URL of the previous scene image (for continuity)",
    )


class PromptPreviewResponse(BaseModel):
    """Structured prompt preview returned to the client."""

    prompt_text: str = Field(description="The final assembled prompt string")
    negative_prompt: str = Field(description="Negative prompt tokens")
    parameters: dict = Field(description="Structured breakdown of prompt components")
    dialogue_direction: Optional[list] = Field(
        default=None,
        description="Per-line performance directions (Stage 2 only)",
    )
    reference_count: Optional[int] = Field(
        default=None,
        description="Expected number of reference images (Stage 1 only)",
    )
    provider: str = Field(description="Target AI provider")
    model_label: str = Field(description="User-facing model tier")
    stage: str = Field(description="Which pipeline stage this prompt is for")


class TemplateItem(BaseModel):
    """A prompt template definition."""

    id: str = Field(description="Template identifier")
    name: str = Field(description="Display name")
    description: str = Field(description="What the template emphasizes")
    stage1_intensity: str = Field(description="Stage 1 detail level")
    stage2_intensity: str = Field(description="Stage 2 detail level")


# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------


@router.post(
    "/prompts/preview-stage1",
    response_model=PromptPreviewResponse,
    status_code=status.HTTP_200_OK,
    summary="Preview a Stage 1 (scene image) prompt",
)
async def preview_stage1(
    body: PreviewStage1Request,
    db: AsyncSession = Depends(get_db),
    user: dict = Depends(get_current_user),
) -> dict:
    """Preview the Stage 1 prompt that would be used to generate a scene image.

    Fetches the scene, its characters, and the story metadata, then
    assembles a full prompt that can be reviewed before generation.
    No generation is triggered.
    """
    story_svc = StoryService(db)
    char_svc = CharacterService(db)
    scene_svc = ScenePlanner(db)

    # Validate story ownership
    story = await story_svc.get_by_id(body.story_id, user_id=_user_id(user))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )

    # Get the scene
    scene = await scene_svc.get_by_id(body.scene_id)
    if scene is None or str(scene.story_id) != str(body.story_id):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found in this story",
        )

    # Get all characters in the story
    characters = await char_svc.list_by_story(body.story_id)

    # Build the prompt
    prompt = PromptBuilder.build_stage1_prompt(
        scene=scene,
        characters=characters,
        model_label=body.model_label,
        provider=body.provider,
        template_id=body.template_id,
        aspect_ratio=story.aspect_ratio,
        genre=story.genre,
        audience=story.audience,
    )

    return {
        "prompt_text": prompt["prompt_text"],
        "negative_prompt": prompt.get("negative_prompt", ""),
        "parameters": prompt.get("parameters", {}),
        "reference_count": prompt.get("reference_count"),
        "provider": prompt.get("provider", body.provider),
        "model_label": prompt.get("model_label", body.model_label),
        "stage": "stage1",
    }


@router.post(
    "/prompts/preview-stage2",
    response_model=PromptPreviewResponse,
    status_code=status.HTTP_200_OK,
    summary="Preview a Stage 2 (video) prompt",
)
async def preview_stage2(
    body: PreviewStage2Request,
    db: AsyncSession = Depends(get_db),
    user: dict = Depends(get_current_user),
) -> dict:
    """Preview the Stage 2 prompt that would be used to generate a video segment.

    Fetches the scene, its dialogue, characters, and reference image
    selection, then assembles the full video prompt. Includes per-line
    performance directions based on emotional annotations.
    No generation is triggered.
    """
    story_svc = StoryService(db)
    char_svc = CharacterService(db)
    scene_svc = ScenePlanner(db)
    continuity_mgr = ContinuityStateManager(db)

    # Validate story ownership
    story = await story_svc.get_by_id(body.story_id, user_id=_user_id(user))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found",
        )

    # Get the scene
    scene = await scene_svc.get_by_id(body.scene_id)
    if scene is None or str(scene.story_id) != str(body.story_id):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scene not found in this story",
        )

    # Get all characters in the story
    characters = await char_svc.list_by_story(body.story_id)

    # Select reference images
    ref_mgr = ReferenceImageManager()
    selected_refs = ref_mgr.select_refs(
        scene=scene,
        characters=characters,
        previous_scene_image_url=body.previous_scene_image_url,
    )

    # Get continuity context
    segment_index = scene.index
    continuity_context = await continuity_mgr.get_continuity_context(
        body.story_id,
        segment_index,
        current_scene=scene,
    )

    # Build the prompt
    prompt = PromptBuilder.build_stage2_prompt(
        scene=scene,
        selected_refs=selected_refs,
        model_label=body.model_label,
        provider=body.provider,
        template_id=body.template_id,
        aspect_ratio=story.aspect_ratio,
        genre=story.genre,
        continuity_context=continuity_context,
    )

    return {
        "prompt_text": prompt["prompt_text"],
        "negative_prompt": prompt.get("negative_prompt", ""),
        "parameters": prompt.get("parameters", {}),
        "dialogue_direction": prompt.get("dialogue_direction"),
        "provider": prompt.get("provider", body.provider),
        "model_label": prompt.get("model_label", body.model_label),
        "stage": "stage2",
    }


@router.get(
    "/prompts/templates",
    response_model=list[TemplateItem],
    summary="List available prompt templates",
)
async def list_templates(
    db: AsyncSession = Depends(get_db),
) -> list[dict]:
    """Return the list of available prompt templates for the Prompt Wizard.

    Templates are loaded from the prompt_templates database table
    (Slice 1.7 — Prompt Engine infra). If the table is empty or the
    database is unavailable, hardcoded presets are used as a fallback.

    These represent different prompt styles (balanced, visual focus,
    performance focus, fast, cinematic) that non-technical users can
    choose from in the Prompt Wizard.
    """
    from app.services.prompt_builder import async_get_templates

    templates = await async_get_templates()
    return [
        {
            "id": t["id"],
            "name": t["name"],
            "description": t["description"],
            "stage1_intensity": t["stage1_intensity"],
            "stage2_intensity": t["stage2_intensity"],
        }
        for t in templates
    ]


# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------

# UUID namespace for generating deterministic user IDs from Firebase UIDs.
# Same as used in stories.py, characters.py, and scenes.py.
_USER_NAMESPACE = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")


def _user_id(user: dict) -> uuid.UUID:
    """Extract the user UUID from the Firebase token claims.

    Uses uuid.uuid5() to deterministically map Firebase UIDs to
    internal user UUIDs. In mock auth mode, 'mock-user-001' maps
    to the same UUID every time.
    """
    firebase_uid = user["uid"]
    return uuid.uuid5(_USER_NAMESPACE, firebase_uid)
