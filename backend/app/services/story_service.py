"""Story service — CRUD operations for story projects.

All business logic for stories lives here. Route handlers
are thin — validate input, call service, return response.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional, Sequence

from sqlalchemy import select, func, or_
from sqlalchemy.sql import Select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.models.character import Character
from app.models.scene import Scene
from app.models.story import Story


class StoryService:
    """CRUD and query operations for Story entities."""

    def __init__(self, session: AsyncSession):
        self.session = session

    async def create(
        self,
        user_id: uuid.UUID,
        *,
        title: str,
        premise: str = "",
        genre: Optional[str] = None,
        audience: Optional[str] = None,
        dialogue_style: Optional[str] = None,
        model_selection: str = "Spotlight",
        aspect_ratio: str = "9:16",
        language: str = "en",
    ) -> Story:
        """Create a new story project.

        Args:
            user_id: The owning user's UUID.
            title: Story title (required).
            premise: Story concept text.
            genre: Story genre.
            audience: Target audience.
            dialogue_style: Dialogue tone.
            model_selection: AI model tier.
            aspect_ratio: Output aspect ratio.
            language: ISO language code.

        Returns:
            The created Story.
        """
        story = Story(
            user_id=user_id,
            title=title,
            premise=premise,
            genre=genre,
            audience=audience,
            dialogue_style=dialogue_style,
            model_selection=model_selection,
            aspect_ratio=aspect_ratio,
            language=language,
        )
        self.session.add(story)
        await self.session.commit()
        await self.session.refresh(story)
        return story

    async def get_by_id(
        self, story_id: uuid.UUID, user_id: Optional[uuid.UUID] = None
    ) -> Optional[Story]:
        """Get a story by its ID, optionally scoped to a user.

        Args:
            story_id: The story UUID.
            user_id: If provided, only return if owned by this user.

        Returns:
            Story if found, None otherwise.
        """
        filters = [
            Story.story_id == story_id,
            Story.deleted_at.is_(None),
        ]
        if user_id:
            filters.append(Story.user_id == user_id)

        result = await self.session.execute(
            select(Story).where(*filters)
        )
        return result.scalars().first()

    async def list_by_user(
        self,
        user_id: uuid.UUID,
        *,
        status: Optional[str] = None,
        search: Optional[str] = None,
        sort_by: str = "updated_at",
        sort_desc: bool = True,
        limit: int = 50,
        offset: int = 0,
    ) -> tuple[Sequence[Story], int]:
        """List stories for a user with optional filters and pagination.

        Args:
            user_id: The owning user's UUID.
            status: Filter by story status (draft, generating, completed, failed).
            search: Text search in title and premise.
            sort_by: Field to sort by.
            sort_desc: Sort descending if True.
            limit: Maximum stories to return.
            offset: Pagination offset.

        Returns:
            Tuple of (stories, total_count).
        """
        filters = [
            Story.user_id == user_id,
            Story.deleted_at.is_(None),
        ]

        if status:
            filters.append(Story.status == status)

        # Count query
        count_query = select(func.count()).select_from(Story).where(*filters)
        if search:
            search_filter = or_(
                Story.title.ilike(f"%{search}%"),
                Story.premise.ilike(f"%{search}%"),
            )
            count_query = count_query.where(search_filter)
        total = (await self.session.execute(count_query)).scalar_one()

        # List query
        list_query = select(Story).where(*filters)
        if search:
            list_query = list_query.where(search_filter)

        # Sort
        sort_col = getattr(Story, sort_by, Story.updated_at)
        if sort_desc:
            list_query = list_query.order_by(sort_col.desc())
        else:
            list_query = list_query.order_by(sort_col.asc())

        list_query = list_query.offset(offset).limit(limit)

        stories = (await self.session.execute(list_query)).scalars().all()
        return stories, total

    async def update(
        self,
        story_id: uuid.UUID,
        user_id: uuid.UUID,
        **fields,
    ) -> Optional[Story]:
        """Update a story's fields. Only provided fields are changed.

        Args:
            story_id: The story UUID.
            user_id: For authorization — must match the owner.
            **fields: Story attributes to update.

        Returns:
            Updated Story, or None if not found / not owned.
        """
        story = await self.get_by_id(story_id, user_id=user_id)
        if story is None:
            return None

        # Block updates during generation
        if story.status == "generating":
            allowed = {"title", "premise"}
            for key in fields:
                if key not in allowed:
                    raise ValueError(
                        "Cannot update story while generation is in progress."
                    )

        for key, value in fields.items():
            if hasattr(story, key):
                setattr(story, key, value)

        story.updated_at = datetime.now(timezone.utc)
        self.session.add(story)
        await self.session.commit()
        await self.session.refresh(story)
        return story

    async def delete(
        self, story_id: uuid.UUID, user_id: uuid.UUID
    ) -> bool:
        """Soft-delete a story. Cascades to scenes and segments.

        Args:
            story_id: The story UUID.
            user_id: Must match the owner.

        Returns:
            True if deleted, False if not found.
        """
        story = await self.get_by_id(story_id, user_id=user_id)
        if story is None:
            return False

        story.deleted_at = datetime.now(timezone.utc)
        story.status = "failed"
        story.updated_at = datetime.now(timezone.utc)
        self.session.add(story)
        await self.session.commit()
        return True

    async def duplicate(
        self, story_id: uuid.UUID, user_id: uuid.UUID
    ) -> Optional[Story]:
        """Duplicate a story with a new title. Deep-copies characters and scenes.

        Copies every character and scene from the original story into the copy,
        with new UUIDs. Character UUID references inside scenes (characters_present,
        primary_speaker, primary_listener) are remapped to the matching copy.

        Args:
            story_id: The story UUID to duplicate.
            user_id: Must match the owner.

        Returns:
            New Story copy, or None if source not found.
        """
        original = await self.get_by_id(story_id, user_id=user_id)
        if original is None:
            return None

        # 1. Create the story copy
        copy = Story(
            user_id=user_id,
            title=f"{original.title} (Copy)",
            premise=original.premise,
            genre=original.genre,
            audience=original.audience,
            dialogue_style=original.dialogue_style,
            model_selection=original.model_selection,
            aspect_ratio=original.aspect_ratio,
            language=original.language,
            status="draft",
        )
        self.session.add(copy)
        await self.session.flush()  # Assign story_id without committing

        # 2. Deep-copy characters — build old→new UUID map for scene remapping
        char_result = await self.session.execute(
            select(Character).where(Character.story_id == story_id)
        )
        original_characters = char_result.scalars().all()

        char_id_map: dict[uuid.UUID, uuid.UUID] = {}
        for orig_char in original_characters:
            new_char_id = uuid.uuid4()
            char_id_map[orig_char.character_id] = new_char_id
            self.session.add(
                Character(
                    character_id=new_char_id,
                    user_id=orig_char.user_id,
                    story_id=copy.story_id,
                    name=orig_char.name,
                    role=orig_char.role,
                    visual_attributes=orig_char.visual_attributes,
                    voice_attributes=orig_char.voice_attributes,
                    personality_traits=orig_char.personality_traits,
                    speech_patterns=orig_char.speech_patterns,
                    relationships=orig_char.relationships,
                    is_cast_member=False,  # Copies are not library entries
                )
            )

        # 3. Deep-copy scenes — remap character UUIDs in JSON fields
        scene_result = await self.session.execute(
            select(Scene)
            .where(Scene.story_id == story_id)
            .order_by(Scene.index)
        )
        original_scenes = scene_result.scalars().all()

        for orig_scene in original_scenes:
            # Remap characters_present (list of UUID strings → list of new UUID strings)
            new_characters_present = [
                str(char_id_map[uuid.UUID(cid)])
                for cid in orig_scene.characters_present
                if uuid.UUID(cid) in char_id_map
            ]

            # Remap primary_speaker and primary_listener
            new_primary_speaker = None
            if orig_scene.primary_speaker and orig_scene.primary_speaker in char_id_map:
                new_primary_speaker = char_id_map[orig_scene.primary_speaker]

            new_primary_listener = None
            if orig_scene.primary_listener and orig_scene.primary_listener in char_id_map:
                new_primary_listener = char_id_map[orig_scene.primary_listener]

            # Remap speaker_ids inside dialogue_script lines
            new_dialogue = []
            for line in orig_scene.dialogue_script:
                old_speaker = uuid.UUID(line["speaker_id"]) if "speaker_id" in line else None
                new_speaker_id = (
                    str(char_id_map[old_speaker]) if old_speaker and old_speaker in char_id_map
                    else line.get("speaker_id", "")
                )
                new_line = {**line, "speaker_id": new_speaker_id}
                new_dialogue.append(new_line)

            self.session.add(
                Scene(
                    scene_id=uuid.uuid4(),
                    story_id=copy.story_id,
                    index=orig_scene.index,
                    title=orig_scene.title,
                    setting=orig_scene.setting,
                    mood=orig_scene.mood,
                    characters_present=new_characters_present,
                    primary_speaker=new_primary_speaker,
                    primary_listener=new_primary_listener,
                    dialogue_script=new_dialogue,
                    actions=orig_scene.actions,
                    transition_in=orig_scene.transition_in,
                    transition_out=orig_scene.transition_out,
                    estimated_duration_sec=orig_scene.estimated_duration_sec,
                )
            )

        await self.session.commit()
        await self.session.refresh(copy)
        return copy

    async def get_recent_by_user(
        self, user_id: uuid.UUID, limit: int = 5
    ) -> Sequence[Story]:
        """Get the most recently updated stories for a user.

        Used by the Dashboard aggregation.

        Args:
            user_id: The owning user's UUID.
            limit: Maximum number of recent stories.

        Returns:
            List of recent Stories.
        """
        result = await self.session.execute(
            select(Story)
            .where(
                Story.user_id == user_id,
                Story.deleted_at.is_(None),
            )
            .order_by(Story.updated_at.desc())
            .limit(limit)
        )
        return result.scalars().all()

    async def count_by_user(self, user_id: uuid.UUID) -> int:
        """Count total active stories for a user.

        Args:
            user_id: The owning user's UUID.

        Returns:
            Total count of non-deleted stories.
        """
        result = await self.session.execute(
            select(func.count())
            .select_from(Story)
            .where(
                Story.user_id == user_id,
                Story.deleted_at.is_(None),
            )
        )
        return result.scalar_one()
