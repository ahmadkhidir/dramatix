"""GenerationService — central orchestrator for the two-stage generation pipeline.

Coordinates segment creation, Stage 1 image generation via the ModelRouter,
retry logic (max 3 attempts, exponential backoff), GenerationJob tracking,
SceneImage persistence, and segment status lifecycle management.

For MVP (Slice 1.8), only Stage 1 is implemented. Stage 2 video generation
arrives in Slice 1.9.

See docs/Dramatix/features.md F-007 and docs/Dramatix/roadmap.md Slice 1.8.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional, Sequence

from sqlalchemy import select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.base import BaseModelAdapter, ImageResult
from app.models.character import Character
from app.models.generation_job import GenerationJob
from app.models.scene import Scene
from app.models.scene_image import SceneImage
from app.models.segment import Segment
from app.models.story import Story
from app.services.continuity_state_manager import ContinuityStateManager
from app.services.model_router import ModelRouter
from app.services.prompt_builder import PromptBuilder
from app.services.reference_image_manager import ReferenceImageManager

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

MAX_RETRIES = 3
"""Maximum number of retry attempts per stage per segment."""

RETRY_BASE_DELAY_SEC = 2
"""Base delay in seconds for exponential backoff (2s, 4s, 8s)."""


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class GenerationService:
    """Orchestrates the two-stage generation pipeline.

    Manages segment lifecycle, calls into PromptBuilder and ModelRouter,
    tracks GenerationJob records, saves SceneImage results, and updates
    segment status. Designed to be called from both the API layer
    (to initiate generation) and the worker (to process individual jobs).
    """

    def __init__(self, session: AsyncSession):
        """Initialize the generation service.

        Args:
            session: An active async database session.
        """
        self.session = session
        self._router = ModelRouter()
        self._prompt_builder = PromptBuilder()
        self._ref_manager = ReferenceImageManager()
        self._continuity: Optional[ContinuityStateManager] = None

    def _get_continuity(self) -> ContinuityStateManager:
        """Lazily create the continuity state manager."""
        if self._continuity is None:
            self._continuity = ContinuityStateManager(self.session)
        return self._continuity

    # ------------------------------------------------------------------
    # Story-level generation initiation
    # ------------------------------------------------------------------

    async def generate_story(self, story_id: uuid.UUID) -> list[Segment]:
        """Initiate generation for all scenes in a story.

        Creates a Segment for each scene (if not already created),
        initializes the continuity state, and commits the segments
        to the database. The caller (API or worker) is responsible
        for enqueuing individual segment jobs.

        Args:
            story_id: The story UUID to generate.

        Returns:
            The list of created or existing segments, ordered by index.

        Raises:
            ValueError: If the story has no scenes or is not in a
                valid state for generation.
        """
        # Load the story
        story = await self._get_story(story_id)
        if story is None:
            raise ValueError(f"Story {story_id} not found")

        # Validate story state
        if story.status in ("generating",):
            raise ValueError(
                f"Story {story_id} is already generating. "
                f"Wait for it to complete or cancel first."
            )

        # Load scenes ordered by index
        scenes = await self._get_scenes(story_id)
        if not scenes:
            raise ValueError(
                f"Story {story_id} has no scenes. "
                f"Add scenes before generating."
            )

        # Create or fetch segments (one per scene)
        segments = await self._ensure_segments(story, scenes)

        # Initialize continuity state
        await self._get_continuity().initialize_state(story_id)

        # Update story status to generating
        story.status = "generating"
        story.updated_at = datetime.now(timezone.utc)
        self.session.add(story)
        await self.session.commit()

        return segments

    async def cancel_generation(self, story_id: uuid.UUID) -> bool:
        """Cancel an in-progress generation.

        Marks any queued segments as failed and the story as failed.
        Completed segments are preserved.

        Args:
            story_id: The story UUID to cancel.

        Returns:
            True if the story was found and cancelled.
        """
        story = await self._get_story(story_id)
        if story is None:
            return False

        # Mark pending/running segments as failed
        segments = await self._get_segments(story_id)
        for seg in segments:
            if seg.status in ("pending", "stage1_running"):
                seg.status = "failed"
                seg.updated_at = datetime.now(timezone.utc)
                self.session.add(seg)

        story.status = "failed"
        story.updated_at = datetime.now(timezone.utc)
        self.session.add(story)
        await self.session.commit()
        return True

    # ------------------------------------------------------------------
    # Stage 1: Scene Image Generation (Slice 1.8)
    # ------------------------------------------------------------------

    async def process_stage1(
        self,
        segment_id: uuid.UUID,
        *,
        attempt: int = 0,
    ) -> Optional[SceneImage]:
        """Process Stage 1 image generation for a single segment.

        Builds the Stage 1 prompt, calls the image model adapter,
        saves the SceneImage result, and updates the segment status.
        On failure, increments the retry count. If retries remain,
        the caller should re-enqueue with a backoff delay.

        Args:
            segment_id: The segment to generate an image for.
            attempt: The current attempt number (0 = first attempt).

        Returns:
            The created SceneImage on success, or None on failure.

        Raises:
            ValueError: If the segment or its parent story/scene
                cannot be loaded.
        """
        # Load segment with related data
        segment = await self._get_segment(segment_id)
        if segment is None:
            raise ValueError(f"Segment {segment_id} not found")

        story = await self._get_story(segment.story_id)
        if story is None:
            raise ValueError(f"Story {segment.story_id} not found")

        scene = await self._get_scene(segment.scene_id)
        if scene is None:
            raise ValueError(f"Scene {segment.scene_id} not found")

        characters = await self._get_characters(segment.story_id)

        # Get the image adapter
        adapter = self._router.get_adapter("stage1")
        if adapter is None:
            raise RuntimeError("No image generation adapter available")

        provider = _infer_provider(adapter)

        # Update segment status
        segment.status = "stage1_running"
        segment.updated_at = datetime.now(timezone.utc)
        self.session.add(segment)
        await self.session.commit()

        # Build the Stage 1 prompt
        continuity_context = await self._get_continuity().get_continuity_context(
            story_id=segment.story_id,
            segment_index=segment.index,
            current_scene=scene,
        )

        prompt = self._prompt_builder.build_stage1_prompt(
            scene=scene,
            characters=characters,
            model_label=story.model_selection,
            provider=provider,
            continuity_context=continuity_context,
            aspect_ratio=story.aspect_ratio,
            genre=story.genre,
            audience=story.audience,
            dialogue_style=story.dialogue_style,
        )

        # Create the GenerationJob record
        job = GenerationJob(
            segment_id=segment_id,
            story_id=segment.story_id,
            stage="stage1",
            model_label=story.model_selection,
            provider=provider,
            attempt=attempt,
            status="running",
            parameters={"prompt": prompt, "attempt": attempt},
        )
        job.started_at = datetime.now(timezone.utc)
        self.session.add(job)
        await self.session.commit()

        # ── Call the image model ────────────────────────────────
        try:
            result: ImageResult = await adapter.generate_image(
                prompt=prompt,
                ref_images=None,  # Stage 1 doesn't use char refs yet
            )
        except Exception as exc:
            # Record the failure
            job.status = "failed"
            job.error = str(exc)
            job.completed_at = datetime.now(timezone.utc)
            self.session.add(job)

            # Update segment retry count
            segment.stage1_retry_count += 1
            segment.updated_at = datetime.now(timezone.utc)

            if segment.stage1_retry_count >= MAX_RETRIES:
                segment.status = "failed"
            else:
                segment.status = "pending"  # will be retried

            self.session.add(segment)
            await self.session.commit()
            return None

        # ── Save the result ────────────────────────────────────
        scene_image = self._save_stage1_result(
            segment=segment,
            story_id=segment.story_id,
            result=result,
            provider=provider,
            model_label=story.model_selection,
            prompt_text=prompt.get("prompt_text", ""),
        )
        self.session.add(scene_image)

        # Store the Stage 1 prompt on the segment for reference
        segment.stage1_prompt = prompt
        segment.status = "stage1_completed"
        segment.updated_at = datetime.now(timezone.utc)
        self.session.add(segment)

        # Update the generation job
        job.status = "completed"
        job.result = {
            "image_url": result.image_url,
            "thumbnail_url": result.thumbnail_url,
            "width": result.width,
            "height": result.height,
            "generation_time_ms": result.generation_time_ms,
        }
        job.completed_at = datetime.now(timezone.utc)
        self.session.add(job)

        # Update continuity state with the new scene image
        await self._get_continuity().update_after_segment(
            story_id=segment.story_id,
            segment_index=segment.index,
            scene_image_url=result.image_url,
            scene_image_id=scene_image.image_id,
            emotional_state=scene.mood,
            last_speaker=_get_last_speaker_name(scene, characters),
        )

        await self.session.commit()
        await self.session.refresh(scene_image)

        # Check if all segments are complete
        await self._check_story_completion(segment.story_id)

        return scene_image

    # ------------------------------------------------------------------
    # Progress querying
    # ------------------------------------------------------------------

    async def get_progress(self, story_id: uuid.UUID) -> dict:
        """Get the current generation progress for a story.

        Returns a dict suitable for the frontend Generation Progress screen,
        listing each segment with its status and any available thumbnails.

        Args:
            story_id: The story UUID.

        Returns:
            A dict with keys:
                - story_id: UUID string
                - status: overall story status
                - segments: list of segment progress dicts
                - total_segments: int
                - completed_segments: int
        """
        segments = await self._get_segments(story_id)

        segment_list = []
        completed = 0
        for seg in segments:
            # Fetch the scene image if one exists
            scene_image = await self._get_scene_image(seg.segment_id)
            scene = await self._get_scene(seg.scene_id)

            segment_list.append({
                "segment_id": str(seg.segment_id),
                "index": seg.index,
                "scene_title": scene.title if scene else f"Scene {seg.index + 1}",
                "status": seg.status,
                "thumbnail_url": scene_image.thumbnail_url if scene_image else None,
                "image_url": scene_image.image_url if scene_image else None,
                "stage1_retry_count": seg.stage1_retry_count,
            })

            if seg.status == "completed":
                completed += 1

        story = await self._get_story(story_id)

        return {
            "story_id": str(story_id),
            "status": story.status if story else "unknown",
            "segments": segment_list,
            "total_segments": len(segments),
            "completed_segments": completed,
        }

    # ------------------------------------------------------------------
    # Internal — data loading helpers
    # ------------------------------------------------------------------

    async def _get_story(self, story_id: uuid.UUID) -> Optional[Story]:
        result = await self.session.execute(
            select(Story).where(Story.story_id == story_id)
        )
        return result.scalars().first()

    async def _get_segment(self, segment_id: uuid.UUID) -> Optional[Segment]:
        result = await self.session.execute(
            select(Segment).where(Segment.segment_id == segment_id)
        )
        return result.scalars().first()

    async def _get_segments(self, story_id: uuid.UUID) -> Sequence[Segment]:
        result = await self.session.execute(
            select(Segment)
            .where(Segment.story_id == story_id)
            .order_by(Segment.index)
        )
        return result.scalars().all()

    async def _get_scene(self, scene_id: uuid.UUID) -> Optional[Scene]:
        result = await self.session.execute(
            select(Scene).where(Scene.scene_id == scene_id)
        )
        return result.scalars().first()

    async def _get_scenes(self, story_id: uuid.UUID) -> Sequence[Scene]:
        result = await self.session.execute(
            select(Scene)
            .where(Scene.story_id == story_id)
            .order_by(Scene.index)
        )
        return result.scalars().all()

    async def _get_characters(self, story_id: uuid.UUID) -> Sequence[Character]:
        result = await self.session.execute(
            select(Character).where(Character.story_id == story_id)
        )
        return result.scalars().all()

    async def _get_scene_image(
        self, segment_id: uuid.UUID
    ) -> Optional[SceneImage]:
        result = await self.session.execute(
            select(SceneImage).where(SceneImage.segment_id == segment_id)
        )
        return result.scalars().first()

    # ------------------------------------------------------------------
    # Internal — segment management
    # ------------------------------------------------------------------

    async def _ensure_segments(
        self,
        story: Story,
        scenes: Sequence[Scene],
    ) -> list[Segment]:
        """Create segments for scenes that don't have one yet.

        Each scene gets exactly one segment. Existing segments are
        preserved to avoid re-creating them on re-generation.

        Args:
            story: The parent story.
            scenes: Ordered list of scenes.

        Returns:
            The full list of segments (existing + newly created).
        """
        existing = await self._get_segments(story.story_id)
        existing_by_scene = {seg.scene_id: seg for seg in existing}

        segments: list[Segment] = []
        for i, scene in enumerate(scenes):
            if scene.scene_id in existing_by_scene:
                seg = existing_by_scene[scene.scene_id]
                if seg.status == "failed":
                    # Reset failed segments for re-generation
                    seg.status = "pending"
                    seg.stage1_retry_count = 0
                    seg.updated_at = datetime.now(timezone.utc)
                    self.session.add(seg)
                segments.append(seg)
            else:
                seg = Segment(
                    story_id=story.story_id,
                    scene_id=scene.scene_id,
                    index=i,
                    status="pending",
                )
                self.session.add(seg)
                segments.append(seg)

        await self.session.commit()
        return segments

    # ------------------------------------------------------------------
    # Internal — result persistence
    # ------------------------------------------------------------------

    @staticmethod
    def _save_stage1_result(
        segment: Segment,
        story_id: uuid.UUID,
        result: ImageResult,
        provider: str,
        model_label: str,
        prompt_text: str,
    ) -> SceneImage:
        """Create a SceneImage record from a successful Stage 1 result.

        Args:
            segment: The segment this image belongs to.
            story_id: The parent story UUID.
            result: The normalized image generation result.
            provider: The AI provider used.
            model_label: The user-facing model tier.
            prompt_text: The prompt string sent to the model.

        Returns:
            A new SceneImage instance (not yet persisted).
        """
        return SceneImage(
            segment_id=segment.segment_id,
            story_id=story_id,
            image_url=result.image_url,
            thumbnail_url=result.thumbnail_url,
            width=result.width,
            height=result.height,
            model_used=model_label,
            provider_used=provider,
            prompt_used=prompt_text,
            generation_time_ms=result.generation_time_ms,
        )

    # ------------------------------------------------------------------
    # Internal — story completion check
    # ------------------------------------------------------------------

    async def _check_story_completion(self, story_id: uuid.UUID) -> None:
        """Check if all segments are done and update story status accordingly.

        If all segments are at stage1_completed or beyond, the story status
        is set to 'completed'. If any segment failed, the story is marked
        'failed'.

        Args:
            story_id: The story UUID to check.
        """
        segments = await self._get_segments(story_id)
        if not segments:
            return

        story = await self._get_story(story_id)
        if story is None:
            return

        all_complete = all(
            seg.status in ("stage1_completed", "stage2_running", "completed")
            for seg in segments
        )
        any_failed = any(seg.status == "failed" for seg in segments)

        if all_complete:
            story.status = "completed"
            story.updated_at = datetime.now(timezone.utc)
            self.session.add(story)
            await self.session.commit()
        elif any_failed:
            # Check if all non-failed segments are done
            remaining = [s for s in segments if s.status != "failed"]
            if remaining and all(
                s.status in ("stage1_completed", "completed") for s in remaining
            ):
                story.status = "completed"
            else:
                story.status = "failed"
            story.updated_at = datetime.now(timezone.utc)
            self.session.add(story)
            await self.session.commit()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _infer_provider(adapter: BaseModelAdapter) -> str:
    """Infer provider name from an adapter instance.

    Uses the adapter's class name to derive a lowercase provider identifier.

    Args:
        adapter: The AI provider adapter instance.

    Returns:
        Lowercase provider name string.
    """
    class_name = type(adapter).__name__
    # "GeminiAdapter" -> "gemini", "KlingAdapter" -> "kling", etc.
    for suffix in ("Adapter",):
        if class_name.endswith(suffix):
            class_name = class_name[: -len(suffix)]
    return class_name.lower()


def _get_last_speaker_name(
    scene: Scene,
    characters: Sequence[Character],
) -> Optional[str]:
    """Get the name of the last speaker in a scene's dialogue script.

    Args:
        scene: The scene with dialogue_script.
        characters: The characters in the story.

    Returns:
        The character's name, or None if no dialogue exists.
    """
    dialogue = scene.dialogue_script or []
    if not dialogue:
        return None

    last_line = dialogue[-1]
    speaker_id = last_line.get("speaker_id")
    if speaker_id is None:
        return None

    # Convert to UUID for lookup
    try:
        sid = uuid.UUID(str(speaker_id))
    except (ValueError, AttributeError):
        return None

    for ch in characters:
        if ch.character_id == sid:
            return ch.name

    return None
