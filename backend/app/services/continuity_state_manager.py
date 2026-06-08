"""ContinuityStateManager service — maintains story continuity across segments.

Tracks the bridge between generated segments: last scene image URL,
emotional state, character states, and rolling plot summary.

Minimal implementation for Slice 1.7 (Prompt Engine). Full Redis caching
and summarization for 20+ scenes comes in Slice 1.10 (Continuity Engine).

See docs/Dramatix/architecture.md#continuity-context-payload
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.models.continuity_state import ContinuityState
from app.models.scene import Scene


class ContinuityStateManager:
    """Manages per-story continuity state for generation context.

    Provides structured context to PromptBuilder for each segment,
    enabling visual and narrative consistency across segments.
    """

    def __init__(self, session: AsyncSession):
        self.session = session

    # ------------------------------------------------------------------
    # State lifecycle
    # ------------------------------------------------------------------

    async def initialize_state(self, story_id: uuid.UUID) -> ContinuityState:
        """Create the initial continuity state for a story.

        Called when a story's generation begins. Creates one
        ContinuityState row with default values.

        Args:
            story_id: The story UUID to initialize.

        Returns:
            The newly created ContinuityState.
        """
        # Check if a state already exists for this story
        existing = await self._get_by_story(story_id)
        if existing is not None:
            return existing

        state = ContinuityState(
            story_id=story_id,
            last_segment_index=-1,
        )
        self.session.add(state)
        await self.session.commit()
        await self.session.refresh(state)
        return state

    async def get_continuity_context(
        self,
        story_id: uuid.UUID,
        segment_index: int,
        *,
        current_scene: Optional[Scene] = None,
        next_scene: Optional[Scene] = None,
    ) -> dict:
        """Get the structured continuity context for a segment.

        Builds the full context payload as documented in
        architecture.md#continuity-context-payload.

        Args:
            story_id: The story UUID.
            segment_index: The 0-based index of the current segment.
            current_scene: Optional Scene model for the current segment.
            next_scene: Optional Scene model for the next segment
                (used to provide hints).

        Returns:
            A dict with the structured continuity context payload.
        """
        state = await self._get_by_story(story_id)

        context: dict = {
            "segment": {
                "index": segment_index,
            },
        }

        # Previous scene info (from continuity state)
        if state is not None and state.last_segment_index >= 0:
            context["previous_scene"] = {
                "image_url": state.last_scene_image_url,
                "summary": state.last_action or "",
                "emotional_state": state.emotional_state or "neutral",
                "last_speaker": state.last_speaker or "",
                "last_action": state.last_action or "",
            }

        # Current scene info
        if current_scene is not None:
            setting_desc = _describe_setting(current_scene.setting or {})
            characters = current_scene.characters_present or []

            dialogue_preview = ""
            dialogue = current_scene.dialogue_script or []
            if dialogue:
                first_line = dialogue[0]
                dialogue_preview = first_line.get("line_text", "")[:100]

            context["current_scene"] = {
                "setting": setting_desc,
                "characters_present": characters,
                "primary_speaker": str(current_scene.primary_speaker) if current_scene.primary_speaker else None,
                "primary_listener": str(current_scene.primary_listener) if current_scene.primary_listener else None,
                "dialogue_preview": dialogue_preview,
            }

        # Next scene hint (lookahead for better transitions)
        if next_scene is not None:
            next_setting = _describe_setting(next_scene.setting or {})
            current_mood = current_scene.mood if current_scene else ""
            next_mood = next_scene.mood or ""

            context["next_scene_hint"] = {
                "summary": next_scene.title or f"Scene {segment_index + 2}",
                "mood_shift": _describe_mood_shift(current_mood, next_mood)
                if current_mood and next_mood
                else None,
            }

        # Character states from continuity registry
        if state is not None and state.character_states:
            context["character_states"] = state.character_states

        # Emotional timeline
        if state is not None and state.emotional_timeline:
            context["emotional_timeline"] = state.emotional_timeline

        return context

    async def update_after_segment(
        self,
        story_id: uuid.UUID,
        segment_index: int,
        *,
        scene_image_url: Optional[str] = None,
        scene_image_id: Optional[uuid.UUID] = None,
        emotional_state: Optional[str] = None,
        last_speaker: Optional[str] = None,
        last_action: Optional[str] = None,
    ) -> Optional[ContinuityState]:
        """Update the continuity state after a segment completes.

        Args:
            story_id: The story UUID.
            segment_index: The index of the completed segment.
            scene_image_url: URL of the generated scene image.
            scene_image_id: ID of the generated SceneImage.
            emotional_state: The emotional tone after this segment.
            last_speaker: Name of the character who spoke last.
            last_action: Most recent significant action description.

        Returns:
            Updated ContinuityState, or None if not found.
        """
        state = await self._get_by_story(story_id)
        if state is None:
            return None

        state.last_segment_index = segment_index

        if scene_image_url is not None:
            state.last_scene_image_url = scene_image_url
        if scene_image_id is not None:
            state.last_scene_image_id = scene_image_id
        if emotional_state is not None:
            state.emotional_state = emotional_state
        if last_speaker is not None:
            state.last_speaker = last_speaker
        if last_action is not None:
            state.last_action = last_action

        # Append to emotional timeline if provided
        if emotional_state is not None:
            timeline = list(state.emotional_timeline or [])
            timeline.append({
                "segment_index": segment_index,
                "emotional_state": emotional_state,
            })
            state.emotional_timeline = timeline

        state.updated_at = datetime.now(timezone.utc)
        self.session.add(state)
        await self.session.commit()
        await self.session.refresh(state)
        return state

    # ------------------------------------------------------------------
    # Internal helpers
    # ------------------------------------------------------------------

    async def _get_by_story(self, story_id: uuid.UUID) -> Optional[ContinuityState]:
        """Get the continuity state for a story."""
        result = await self.session.execute(
            select(ContinuityState).where(
                ContinuityState.story_id == story_id
            )
        )
        return result.scalars().first()


# ---------------------------------------------------------------------------
# Helper functions
# ---------------------------------------------------------------------------


def _describe_setting(setting: dict) -> str:
    """Build a concise location/mood description from a setting dict.

    Args:
        setting: A dict with keys like location, time_of_day, lighting, atmosphere.

    Returns:
        A human-readable setting description string.
    """
    parts = []
    if setting.get("location"):
        parts.append(setting["location"])
    if setting.get("time_of_day"):
        parts.append(setting["time_of_day"])
    if not parts:
        parts.append("Unspecified setting")
    return ", ".join(parts)


def _describe_mood_shift(from_mood: str, to_mood: str) -> str:
    """Describe the emotional transition between two moods.

    Args:
        from_mood: The mood of the current scene.
        to_mood: The mood of the next scene.

    Returns:
        A string describing the mood transition.
    """
    return f"{from_mood} → {to_mood}"
