"""ScenePlanner service — CRUD and orchestration for story scenes.

Handles scene lifecycle: create, update, delete, list, reorder,
split, merge, and auto-segmentation via text generation adapter.

See docs/Dramatix/features.md F-004 and docs/Dramatix/roadmap.md Slice 1.5.
"""

import math
import uuid
from datetime import datetime, timezone
from typing import Optional, Sequence

from sqlalchemy import delete, func, select, update
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.base import BaseModelAdapter, TextResult
from app.models.character import Character
from app.models.generation_job import GenerationJob
from app.models.scene import Scene
from app.models.scene_image import SceneImage
from app.models.segment import Segment

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

# Free tier MVP limit
MAX_SCENES_PER_STORY = 5
# Minimum scenes required to proceed
MIN_SCENES_PER_STORY = 1


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class ScenePlanner:
    """Scene CRUD and orchestration logic.

    Injected with a database session and an optional text-capable AI adapter
    for auto-segmentation. The adapter is optional because manual scene
    creation does not require AI.
    """

    def __init__(
        self,
        session: AsyncSession,
        text_adapter: Optional[BaseModelAdapter] = None,
    ):
        """Initialize the ScenePlanner.

        Args:
            session: Async database session.
            text_adapter: AI adapter with text generation capability for
                auto-segmentation. Can be None if only manual scene
                operations are needed.
        """
        self.session = session
        self.text_adapter = text_adapter

    # ------------------------------------------------------------------
    # CRUD
    # ------------------------------------------------------------------

    async def create(
        self,
        story_id: uuid.UUID,
        *,
        title: Optional[str] = None,
        setting: Optional[dict] = None,
        mood: Optional[str] = None,
        characters_present: Optional[list] = None,
        primary_speaker: Optional[uuid.UUID] = None,
        primary_listener: Optional[uuid.UUID] = None,
        transition_in: Optional[str] = None,
        transition_out: Optional[str] = None,
        actions: Optional[list] = None,
    ) -> Scene:
        """Create a new scene in a story.

        The scene is appended at the end (highest index + 1).

        Args:
            story_id: Parent story UUID.
            title: Optional scene title.
            setting: Location, time of day, lighting dict.
            mood: Emotional tone string.
            characters_present: List of character UUIDs as strings.
            primary_speaker: Character with most dialogue.
            primary_listener: Character being addressed.
            transition_in: How scene begins.
            transition_out: How scene ends.
            actions: Non-dialogue events list.

        Returns:
            The created Scene.

        Raises:
            ValueError: If story's scene limit is exceeded.
            ValueError: If characters_present include IDs not in the story's cast.
        """
        # Enforce per-story scene limit
        count = await self.count_by_story(story_id)
        if count >= MAX_SCENES_PER_STORY:
            raise ValueError(
                f"Story already has the maximum of {MAX_SCENES_PER_STORY} "
                f"scenes (free tier limit)."
            )

        # Validate characters exist in story cast
        char_ids = [uuid.UUID(c) for c in (characters_present or [])]
        if char_ids:
            await self._validate_characters_in_story(story_id, char_ids)

        # Validate primary speaker / listener are in characters_present
        if primary_speaker is not None and primary_speaker not in char_ids:
            raise ValueError(
                "primary_speaker must be one of the characters_present"
            )
        if primary_listener is not None and primary_listener not in char_ids:
            raise ValueError(
                "primary_listener must be one of the characters_present"
            )

        # Determine next index
        next_index = await self._next_index(story_id)

        scene = Scene(
            story_id=story_id,
            index=next_index,
            title=title,
            setting=setting or {},
            mood=mood,
            characters_present=[str(c) for c in char_ids],
            primary_speaker=primary_speaker,
            primary_listener=primary_listener,
            transition_in=transition_in,
            transition_out=transition_out,
            actions=actions or [],
        )
        self.session.add(scene)
        await self.session.commit()
        await self.session.refresh(scene)
        return scene

    async def get_by_id(
        self,
        scene_id: uuid.UUID,
        story_id: Optional[uuid.UUID] = None,
    ) -> Optional[Scene]:
        """Get a scene by ID, optionally scoped to a story.

        Args:
            scene_id: The scene UUID.
            story_id: If provided, only return if in this story.

        Returns:
            Scene if found, None otherwise.
        """
        filters = [Scene.scene_id == scene_id]
        if story_id:
            filters.append(Scene.story_id == story_id)

        result = await self.session.execute(select(Scene).where(*filters))
        return result.scalars().first()

    async def list_by_story(
        self,
        story_id: uuid.UUID,
    ) -> Sequence[Scene]:
        """List all scenes for a story, ordered by index.

        Args:
            story_id: The story UUID.

        Returns:
            List of Scenes in index order.
        """
        result = await self.session.execute(
            select(Scene)
            .where(Scene.story_id == story_id)
            .order_by(Scene.index.asc())
        )
        return result.scalars().all()

    async def update(
        self,
        scene_id: uuid.UUID,
        *,
        title: Optional[str] = None,
        setting: Optional[dict] = None,
        mood: Optional[str] = None,
        characters_present: Optional[list] = None,
        primary_speaker: Optional[uuid.UUID] = None,
        primary_listener: Optional[uuid.UUID] = None,
        transition_in: Optional[str] = None,
        transition_out: Optional[str] = None,
        actions: Optional[list] = None,
        dialogue_script: Optional[list] = None,
        estimated_duration_sec: Optional[int] = None,
    ) -> Optional[Scene]:
        """Update a scene's fields. Only provided non-None fields are changed.

        Args:
            scene_id: The scene UUID.
            title: New title (None = unchanged).
            setting: New setting dict (None = unchanged).
            mood: New mood string (None = unchanged).
            characters_present: New character UUID list (None = unchanged).
            primary_speaker: New primary speaker (None = unchanged).
            primary_listener: New primary listener (None = unchanged).
            transition_in: New transition in (None = unchanged).
            transition_out: New transition out (None = unchanged).
            actions: New actions list (None = unchanged).
            dialogue_script: New dialogue script list (None = unchanged).
            estimated_duration_sec: New estimated duration (None = unchanged).

        Returns:
            Updated Scene, or None if not found.
        """
        scene = await self.get_by_id(scene_id)
        if scene is None:
            return None

        updates: dict = {}
        if title is not None:
            updates["title"] = title
        if setting is not None:
            updates["setting"] = setting
        if mood is not None:
            updates["mood"] = mood
        if characters_present is not None:
            # Convert to strings for JSON storage
            updates["characters_present"] = [str(c) for c in characters_present]
            # Validate they exist in the story
            char_ids = [uuid.UUID(c) for c in updates["characters_present"]]
            await self._validate_characters_in_story(scene.story_id, char_ids)
        if primary_speaker is not None:
            updates["primary_speaker"] = primary_speaker
        if primary_listener is not None:
            updates["primary_listener"] = primary_listener
        if transition_in is not None:
            updates["transition_in"] = transition_in
        if transition_out is not None:
            updates["transition_out"] = transition_out
        if actions is not None:
            updates["actions"] = actions
        if dialogue_script is not None:
            updates["dialogue_script"] = dialogue_script
        if estimated_duration_sec is not None:
            updates["estimated_duration_sec"] = estimated_duration_sec

        if not updates:
            return scene  # Nothing to change

        updates["updated_at"] = datetime.now(timezone.utc)

        stmt = (
            update(Scene)
            .where(Scene.scene_id == scene_id)
            .values(**updates)
        )
        await self.session.execute(stmt)
        await self.session.commit()
        await self.session.refresh(scene)
        return scene

    async def delete(self, scene_id: uuid.UUID) -> bool:
        """Hard-delete a scene, its segment, and re-index remaining scenes.

        Cascade-deletes the associated Segment (and its GenerationJob /
        SceneImage children) before removing the scene.  Without this,
        the ``segments.scene_id`` FK (no ON DELETE CASCADE) blocks the
        scene deletion.

        Args:
            scene_id: The scene UUID.

        Returns:
            True if deleted, False if not found.
        """
        scene = await self.get_by_id(scene_id)
        if scene is None:
            return False

        story_id = scene.story_id
        deleted_index = scene.index

        # Enforce minimum scene count
        count = await self.count_by_story(story_id)
        if count <= MIN_SCENES_PER_STORY:
            raise ValueError(
                f"Cannot delete the last scene. A story must have at least "
                f"{MIN_SCENES_PER_STORY} scene."
            )

        # Cascade-delete the segment for this scene before deleting the scene.
        # The segment FK (segments.scene_id → scenes.scene_id) does not have
        # ON DELETE CASCADE, so we must remove it explicitly.
        await self._delete_segment_for_scene(scene_id)

        # Delete the scene
        await self.session.delete(scene)
        await self.session.flush()

        # Shift remaining scenes' indices down
        await self._shift_indices(story_id, from_index=deleted_index, delta=-1)
        await self.session.commit()
        return True

    async def count_by_story(self, story_id: uuid.UUID) -> int:
        """Count scenes in a story.

        Args:
            story_id: The story UUID.

        Returns:
            Number of scenes.
        """
        result = await self.session.execute(
            select(func.count())
            .select_from(Scene)
            .where(Scene.story_id == story_id)
        )
        return result.scalar_one()

    # ------------------------------------------------------------------
    # Duration estimation
    # ------------------------------------------------------------------

    # Average speaking rate: 2.85 words per second (~171 wpm TTS avg).
    _SECONDS_PER_WORD = 0.35
    # Minimum duration per line (including a beat between lines).
    _MIN_SECONDS_PER_LINE = 1

    @classmethod
    def estimate_duration(
        cls,
        dialogue_script: list[dict],
    ) -> int:
        """Estimate scene duration from dialogue lines and pauses.

        Formula: ceil(total_words × seconds_per_word + total_pause_ms / 1000)
        with a per-line minimum floor.

        Args:
            dialogue_script: List of dialogue line dicts with keys:
                line_text, pause_before_ms, pause_after_ms.

        Returns:
            Estimated duration in whole seconds (minimum 1).
        """
        total_words = 0
        total_pause_ms = 0

        for line in dialogue_script:
            text = line.get("line_text", "")
            word_count = len(text.split()) if text.strip() else 0
            total_words += word_count
            total_pause_ms += line.get("pause_before_ms", 0) or 0
            total_pause_ms += line.get("pause_after_ms", 0) or 0

        speaking_sec = total_words * cls._SECONDS_PER_WORD
        pause_sec = total_pause_ms / 1000.0
        raw_sec = speaking_sec + pause_sec

        # Apply per-line minimum
        min_sec = len(dialogue_script) * cls._MIN_SECONDS_PER_LINE

        return max(int(math.ceil(max(raw_sec, min_sec))), 1)

    # ------------------------------------------------------------------
    # Reorder
    # ------------------------------------------------------------------

    async def reorder(
        self,
        story_id: uuid.UUID,
        scene_order: list[uuid.UUID],
    ) -> Sequence[Scene]:
        """Reorder scenes in a story by providing the new scene ID order.

        All scenes in the story must be accounted for exactly once.

        Args:
            story_id: The story UUID.
            scene_order: Ordered list of scene UUIDs for the new order.

        Returns:
            List of Scenes in their new order.

        Raises:
            ValueError: If the provided order doesn't match all scenes.
        """
        # Verify all scenes match
        existing = await self.list_by_story(story_id)
        existing_ids = {s.scene_id for s in existing}
        provided_ids = set(scene_order)

        if existing_ids != provided_ids:
            raise ValueError(
                "The provided order must include all existing scenes exactly once."
            )

        # Build index map: scene_id → new_index
        index_map = {s_id: idx for idx, s_id in enumerate(scene_order)}

        # Two-pass update to avoid UNIQUE constraint conflicts:
        # Pass 1: shift all indices to a negative range (avoids collisions)
        # Pass 2: update to target indices
        offset = len(index_map) + 10

        import sqlalchemy as sa

        # Pass 1: shift to negative range
        pass1 = sa.case(
            *((Scene.scene_id == s_id, -(idx + offset))
              for s_id, idx in index_map.items())
        )
        stmt1 = (
            update(Scene)
            .where(Scene.story_id == story_id)
            .values(index=pass1, updated_at=datetime.now(timezone.utc))
        )
        await self.session.execute(stmt1)
        await self.session.flush()

        # Pass 2: set target indices
        pass2 = sa.case(
            *((Scene.scene_id == s_id, idx)
              for s_id, idx in index_map.items())
        )
        stmt2 = (
            update(Scene)
            .where(Scene.story_id == story_id)
            .values(index=pass2, updated_at=datetime.now(timezone.utc))
        )
        await self.session.execute(stmt2)
        await self.session.commit()

        return await self.list_by_story(story_id)

    # ------------------------------------------------------------------
    # Split
    # ------------------------------------------------------------------

    async def split(
        self,
        scene_id: uuid.UUID,
        *,
        split_after_character_id: Optional[uuid.UUID] = None,
        new_title: Optional[str] = None,
        new_setting: Optional[dict] = None,
        new_mood: Optional[str] = None,
    ) -> tuple[Optional[Scene], Optional[Scene]]:
        """Split a scene into two. The original keeps its first portion;
        the new scene takes over the latter portion.

        If split_after_character_id is provided, the character's last
        line marks the split point.

        Args:
            scene_id: The scene to split.
            split_after_character_id: Character whose last line is the split point.
            new_title: Title for the new second scene.
            new_setting: Setting for the new scene (defaults to original's).
            new_mood: Mood for the new scene (defaults to original's).

        Returns:
            Tuple of (original_scene, new_scene), or (None, None) if not found.
        """
        scene = await self.get_by_id(scene_id)
        if scene is None:
            return None, None

        # Determine split point in dialogue_script
        script = scene.dialogue_script or []
        if len(script) < 2:
            raise ValueError(
                "Cannot split a scene with fewer than 2 dialogue lines."
            )

        # Find the split index
        split_idx = len(script) // 2  # Default: split in half
        if split_after_character_id is not None:
            # Find the last line spoken by this character
            for i in range(len(script) - 1, -1, -1):
                if script[i].get("speaker_id") == str(split_after_character_id):
                    split_idx = i + 1  # Everything after this line goes to new
                    break
            else:
                raise ValueError(
                    "split_after_character_id not found in the dialogue script."
                )

        if split_idx <= 0 or split_idx >= len(script):
            raise ValueError(
                "Split point would create an empty scene. "
                "Add more dialogue lines."
            )

        # Partition dialogue
        original_script = script[:split_idx]
        new_script = script[split_idx:]

        # Count per-story scene limit
        count = await self.count_by_story(scene.story_id)
        if count >= MAX_SCENES_PER_STORY:
            raise ValueError(
                f"Cannot split: story already has the maximum of "
                f"{MAX_SCENES_PER_STORY} scenes."
            )

        # Update the original scene's dialogue
        stmt_original = (
            update(Scene)
            .where(Scene.scene_id == scene_id)
            .values(
                dialogue_script=original_script,
                updated_at=datetime.now(timezone.utc),
            )
        )
        await self.session.execute(stmt_original)

        # Shift indices for scenes *after* the original to make room
        # for the new scene at scene.index + 1.
        await self._shift_indices(
            scene.story_id, from_index=scene.index + 1, delta=1
        )

        # Create the new scene right after the original
        new_scene = Scene(
            story_id=scene.story_id,
            index=scene.index + 1,
            title=new_title or f"{scene.title or 'Scene'} (Part 2)",
            setting=new_setting if new_setting is not None else scene.setting,
            mood=new_mood or scene.mood,
            characters_present=scene.characters_present,
            primary_speaker=scene.primary_speaker,
            primary_listener=scene.primary_listener,
            dialogue_script=new_script,
            actions=[],
            transition_in=scene.transition_in,
            transition_out=scene.transition_out,
        )
        self.session.add(new_scene)
        await self.session.commit()
        await self.session.refresh(scene)
        await self.session.refresh(new_scene)

        return scene, new_scene

    # ------------------------------------------------------------------
    # Merge
    # ------------------------------------------------------------------

    async def merge(
        self,
        *scene_ids: uuid.UUID,
        merged_title: Optional[str] = None,
    ) -> Optional[Scene]:
        """Merge two or more adjacent scenes into one.

        All scenes must belong to the same story and be consecutive by index.
        Dialogue scripts are concatenated. Settings/mood come from the first scene.

        Args:
            scene_ids: Scene UUIDs to merge (must be 2+).
            merged_title: Title for the merged scene.

        Returns:
            The merged Scene, or None if any scene not found.

        Raises:
            ValueError: If fewer than 2 scenes provided.
            ValueError: If scenes are not from the same story.
            ValueError: If scenes are not consecutive by index.
        """
        if len(scene_ids) < 2:
            raise ValueError("Must provide at least 2 scenes to merge.")

        # Fetch all scenes
        scenes: list[Scene] = []
        for sid in scene_ids:
            scene = await self.get_by_id(sid)
            if scene is None:
                return None
            scenes.append(scene)

        # Verify all same story
        story_ids = {s.story_id for s in scenes}
        if len(story_ids) != 1:
            raise ValueError("All scenes must belong to the same story.")

        # Verify consecutive
        scenes.sort(key=lambda s: s.index)
        for i in range(len(scenes) - 1):
            if scenes[i].index + 1 != scenes[i + 1].index:
                raise ValueError(
                    "Scenes must be consecutive by index to merge."
                )

        story_id = scenes[0].story_id
        first = scenes[0]
        deleted_indices = [s.index for s in scenes[1:]]

        # Concatenate dialogue scripts
        merged_script: list = []
        for s in scenes:
            merged_script.extend(s.dialogue_script or [])

        # Update the first scene with merged data
        stmt = (
            update(Scene)
            .where(Scene.scene_id == first.scene_id)
            .values(
                title=merged_title or first.title,
                dialogue_script=merged_script,
                updated_at=datetime.now(timezone.utc),
            )
        )
        await self.session.execute(stmt)

        # Delete the other scenes (cascade their segments first)
        for s in scenes[1:]:
            await self._delete_segment_for_scene(s.scene_id)
            await self.session.delete(s)
        await self.session.flush()

        # Shift indices to fill the gaps
        # Delete shifts everything above each deleted index by -1
        for deleted_idx in sorted(deleted_indices, reverse=True):
            await self._shift_indices(story_id, from_index=deleted_idx, delta=-1)

        await self.session.commit()
        await self.session.refresh(first)
        return first

    # ------------------------------------------------------------------
    # Auto-segmentation
    # ------------------------------------------------------------------

    async def _get_story_character_map(
        self,
        story_id: uuid.UUID,
    ) -> dict[str, uuid.UUID]:
        """Build a case-insensitive name→UUID map for every character in a story.

        Used during auto-plan to (a) extract display names for the AI prompt
        from the caller's UUID list, and (b) resolve AI-returned character
        names back to UUIDs.

        Args:
            story_id: The story UUID.

        Returns:
            Dict mapping ``name.lower().strip()`` → ``uuid.UUID``.
        """
        result = await self.session.execute(
            select(Character.character_id, Character.name).where(
                Character.story_id == story_id
            )
        )
        return {
            row.name.strip().lower(): row.character_id
            for row in result.all()
        }

    async def auto_plan(
        self,
        story_id: uuid.UUID,
        *,
        premise: str,
        character_ids: list[uuid.UUID],
        genre: Optional[str] = None,
    ) -> list[Scene]:
        """Generate a scene plan automatically from the story premise.

        Uses the text generation adapter (Gemini) to break the premise
        into a sequence of scenes with setting, mood, and character suggestions.

        Args:
            story_id: The story UUID.
            premise: Story premise text to auto-segment.
            character_ids: UUIDs of characters available in the story.
                Display names are resolved from the database.
            genre: Optional genre hint to influence tone.

        Returns:
            List of newly created Scenes.

        Raises:
            RuntimeError: If no text adapter is available.
            ValueError: If scenes already exist (auto-plan only on empty stories).
        """
        # Re-plan is allowed — clear any existing scenes and their segments first.
        # Segments must be deleted before scenes to avoid FK violations.
        existing_count = await self.count_by_story(story_id)
        if existing_count > 0:
            await self._delete_all_segments_for_story(story_id)
            await self.session.execute(
                delete(Scene).where(Scene.story_id == story_id)
            )
            await self.session.flush()

        # Resolve UUIDs → display names for the AI prompt
        story_char_map = await self._get_story_character_map(story_id)
        character_names = [
            name for name, cid in story_char_map.items()
            if cid in character_ids
        ]

        # Build the prompt
        prompt = self._build_auto_plan_prompt(premise, character_names, genre)

        # Generate via text adapter
        result = await self._generate_text(prompt)

        # Parse the response into scene definitions
        scene_defs = self._parse_auto_plan_result(result.text)

        # Enforce free tier limit
        if len(scene_defs) > MAX_SCENES_PER_STORY:
            scene_defs = scene_defs[:MAX_SCENES_PER_STORY]

        # Resolve AI-suggested character names to UUIDs.
        # The AI returns human-readable names; use the story character map.
        name_to_id = story_char_map

        # Create scenes
        scenes: list[Scene] = []
        for i, scene_def in enumerate(scene_defs):
            # Convert character names → UUIDs, keeping only matches
            chars_present_raw = scene_def.get("characters_present", [])
            chars_present_ids: list[str] = []
            for c in chars_present_raw:
                c_key = str(c).strip().lower()
                if c_key and c_key in name_to_id:
                    chars_present_ids.append(str(name_to_id[c_key]))
                # Names not found in the cast are silently dropped.

            scene = Scene(
                story_id=story_id,
                index=i,
                title=scene_def.get("title"),
                setting=scene_def.get("setting", {}),
                mood=scene_def.get("mood"),
                characters_present=chars_present_ids,
                transition_in=scene_def.get("transition_in"),
                transition_out=scene_def.get("transition_out"),
            )
            self.session.add(scene)
            scenes.append(scene)

        await self.session.commit()
        for scene in scenes:
            await self.session.refresh(scene)

        return scenes

    # ------------------------------------------------------------------
    # Validation
    # ------------------------------------------------------------------

    async def is_valid_for_proceed(self, story_id: uuid.UUID) -> tuple[bool, str]:
        """Check if a story's scenes are valid to proceed to dialogue editing.

        Args:
            story_id: The story UUID.

        Returns:
            Tuple of (is_valid, reason). If valid, reason is empty.
        """
        count = await self.count_by_story(story_id)
        if count < MIN_SCENES_PER_STORY:
            return False, (
                f"A story needs at least {MIN_SCENES_PER_STORY} scene. "
                f"Add one to continue."
            )
        return True, ""

    # ------------------------------------------------------------------
    # Cascade helpers
    # ------------------------------------------------------------------

    async def _delete_segment_for_scene(self, scene_id: uuid.UUID) -> None:
        """Delete the Segment (and its children) for a single scene.

        The FK ``segments.scene_id → scenes.scene_id`` has no ON DELETE
        CASCADE, so this must be called before the scene row is removed.
        Child tables (generation_jobs, scene_images) are cleaned up first.

        Args:
            scene_id: The scene UUID whose segment should be removed.
        """
        segment = await self.session.execute(
            select(Segment).where(Segment.scene_id == scene_id)
        )
        seg = segment.scalars().first()
        if seg is None:
            return  # No segment to clean up

        # Delete generation jobs for this segment
        await self.session.execute(
            delete(GenerationJob).where(GenerationJob.segment_id == seg.segment_id)
        )
        # Delete scene images for this segment
        await self.session.execute(
            delete(SceneImage).where(SceneImage.segment_id == seg.segment_id)
        )
        # Delete the segment itself
        await self.session.delete(seg)
        await self.session.flush()

    async def _delete_all_segments_for_story(self, story_id: uuid.UUID) -> None:
        """Bulk-delete all segments (and children) for a story.

        Used by ``auto_plan`` when replacing existing scenes.  Operates in
        FK-safe order: generation_jobs → scene_images → segments.

        Args:
            story_id: The story UUID.
        """
        # Get all segment IDs for this story
        result = await self.session.execute(
            select(Segment.segment_id).where(Segment.story_id == story_id)
        )
        seg_ids = [row[0] for row in result.all()]
        if not seg_ids:
            return

        # Delete generation jobs
        await self.session.execute(
            delete(GenerationJob).where(
                GenerationJob.segment_id.in_(seg_ids)
            )
        )
        # Delete scene images
        await self.session.execute(
            delete(SceneImage).where(
                SceneImage.segment_id.in_(seg_ids)
            )
        )
        # Delete segments
        await self.session.execute(
            delete(Segment).where(Segment.story_id == story_id)
        )
        await self.session.flush()

    # ------------------------------------------------------------------
    # Internal helpers
    # ------------------------------------------------------------------

    async def _next_index(self, story_id: uuid.UUID) -> int:
        """Get the next available index for a new scene in a story.

        Args:
            story_id: The story UUID.

        Returns:
            The next index (current max + 1, or 0 if no scenes exist).
        """
        result = await self.session.execute(
            select(func.coalesce(func.max(Scene.index), -1))
            .where(Scene.story_id == story_id)
        )
        return result.scalar_one() + 1

    async def _shift_indices(
        self, story_id: uuid.UUID, from_index: int, delta: int
    ) -> None:
        """Shift scene indices for scenes at or above from_index by delta.

        Processing order is chosen to avoid unique-constraint collisions
        on ``(story_id, index)``:

        * **Negative delta** (deletion): process in **ascending** index order
          so that a vacated slot is filled before the next scene moves.
        * **Positive delta** (insertion): process in **descending** index
          order so that higher indices are shifted out of the way first.

        Args:
            story_id: The story UUID.
            from_index: Starting index for the shift.
            delta: Amount to add to each scene index (positive or negative).
        """
        order_by = Scene.index.asc() if delta < 0 else Scene.index.desc()

        result = await self.session.execute(
            select(Scene)
            .where(
                Scene.story_id == story_id,
                Scene.index >= from_index,
            )
            .order_by(order_by)
        )
        scenes = result.scalars().all()

        for scene in scenes:
            scene.index = scene.index + delta
            scene.updated_at = datetime.now(timezone.utc)
            self.session.add(scene)

        await self.session.flush()

    async def _validate_characters_in_story(
        self, story_id: uuid.UUID, character_ids: list[uuid.UUID]
    ) -> None:
        """Validate that all character IDs belong to the story's cast.

        Args:
            story_id: The story UUID.
            character_ids: List of character UUIDs to validate.

        Raises:
            ValueError: If any character is not in the story's cast.
        """
        if not character_ids:
            return

        story_chars = await self.session.execute(
            select(Character.character_id).where(
                Character.story_id == story_id,
                Character.character_id.in_(character_ids),
            )
        )
        found_ids = {row[0] for row in story_chars.all()}

        missing = set(character_ids) - found_ids
        if missing:
            raise ValueError(
                f"The following characters are not in the story's cast: "
                f"{', '.join(str(c) for c in missing)}"
            )

    async def _generate_text(self, prompt: str) -> TextResult:
        """Call the text generation adapter to produce LLM output.

        Args:
            prompt: Natural language prompt for the LLM.

        Returns:
            TextResult with generated text.

        Raises:
            RuntimeError: If no text adapter is available.
        """
        if self.text_adapter is None:
            raise RuntimeError(
                "No text generation adapter available. "
                "Auto-segmentation requires a text-capable AI provider."
            )

        return await self.text_adapter.generate_text(prompt)

    @staticmethod
    def _build_auto_plan_prompt(
        premise: str,
        character_names: list[str],
        genre: Optional[str] = None,
    ) -> str:
        """Build a prompt for the LLM to auto-segment a story premise into scenes.

        Args:
            premise: Story premise text.
            character_names: Available character names.
            genre: Optional genre hint.

        Returns:
            A formatted prompt string.
        """
        genre_hint = f" Genre: {genre}." if genre else ""
        chars = ", ".join(character_names) if character_names else "none yet defined"

        return (
            f"You are a screenwriter and scene planner for a dialogue-driven "
            f"short video story.{genre_hint}\n\n"
            f"Story premise: {premise}\n\n"
            f"Available characters: {chars}\n\n"
            f"Break this premise into 2-5 scenes. For each scene, provide:\n"
            f"- title: A short scene title\n"
            f"- setting: location, time of day, atmosphere\n"
            f"- mood: emotional tone of the scene\n"
            f"- characters_present: which characters appear (use exactly these names)\n"
            f"- transition_in: how the scene begins (cut, fade, etc.)\n"
            f"- transition_out: how the scene ends\n\n"
            f"Format your response as a JSON array of scene objects. "
            f"Example:\n"
            f'[{{"title": "The Confrontation", "setting": {{"location": "Kitchen", '
            f'"time": "evening", "mood": "tense"}}, "mood": "tense", '
            f'"characters_present": ["John", "Sarah"], "transition_in": "cut", '
            f'"transition_out": "fade"}}]\n\n'
            f"Return ONLY the JSON array, no other text."
        )

    @staticmethod
    def _parse_auto_plan_result(text: str) -> list[dict]:
        """Parse the LLM response into a list of scene definitions.

        Handles the common case of JSON wrapped in markdown code fences.

        Args:
            text: Raw LLM response text.

        Returns:
            List of dicts with scene fields (title, setting, mood, etc.).

        Raises:
            ValueError: If the response cannot be parsed as JSON.
        """
        import json

        cleaned = text.strip()

        # Strip markdown code fences if present
        if cleaned.startswith("```"):
            # Find end of opening fence
            first_newline = cleaned.find("\n")
            if first_newline != -1:
                cleaned = cleaned[first_newline + 1:]
            # Strip closing fence
            if cleaned.endswith("```"):
                cleaned = cleaned[:-3]
            cleaned = cleaned.strip()

        try:
            parsed = json.loads(cleaned)
        except json.JSONDecodeError as e:
            raise ValueError(
                f"Failed to parse auto-plan result as JSON: {e}. "
                f"Raw response: {text[:200]}..."
            )

        if not isinstance(parsed, list):
            raise ValueError(
                f"Auto-plan result must be a JSON array. Got: {type(parsed).__name__}"
            )

        # Validate each scene dict has required fields
        for i, scene_def in enumerate(parsed):
            if not isinstance(scene_def, dict):
                raise ValueError(
                    f"Scene {i} in auto-plan result is not an object: {scene_def}"
                )
            # Convert characters_present to strings
            if "characters_present" in scene_def:
                scene_def["characters_present"] = [
                    str(c) for c in scene_def["characters_present"]
                ]

        return parsed
