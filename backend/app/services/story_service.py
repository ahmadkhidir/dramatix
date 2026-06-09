"""Story service — CRUD operations for story projects.

All business logic for stories lives here. Route handlers
are thin — validate input, call service, return response.
"""

import base64
import re
import uuid
from datetime import datetime, timezone
from typing import Optional, Sequence

from sqlalchemy import select, func, or_
from sqlalchemy.sql import Select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.config import settings
from app.models.character import Character
from app.models.scene import Scene
from app.models.scene_image import SceneImage
from app.models.story import Story
from app.services.storage import StorageService


class StoryService:
    """CRUD and query operations for Story entities."""

    def __init__(
        self,
        session: AsyncSession,
        storage: Optional[StorageService] = None,
    ):
        self.session = session
        self._storage = storage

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

    async def resolve_cover_urls(
        self, story_ids: list[uuid.UUID]
    ) -> dict[uuid.UUID, str]:
        """Resolve effective cover URLs for multiple stories using the
        auto-fallback chain.

        For each story where cover_image_url is null, this method queries
        the first generated scene image (ordered by generation time) and
        uses its URL as the effective cover. Stories that already have a
        cover_image_url with a non-null value are returned as-is.

        Args:
            story_ids: List of story UUIDs to resolve covers for.

        Returns:
            Dict mapping story_id -> effective cover URL (may be empty
            string if no cover or scene image is available).
        """
        if not story_ids:
            return {}

        # Fetch all stories at once
        story_result = await self.session.execute(
            select(Story.story_id, Story.cover_image_url).where(
                Story.story_id.in_(story_ids),
                Story.deleted_at.is_(None),
            )
        )
        stories = {row.story_id: row.cover_image_url for row in story_result}

        # Stories that already have a cover — use as-is
        cover_map: dict[uuid.UUID, str] = {}
        missing_ids: list[uuid.UUID] = []

        for sid in story_ids:
            url = stories.get(sid)
            if url:
                cover_map[sid] = url
            else:
                missing_ids.append(sid)

        # For stories without an explicit cover, fall back to first scene image
        if missing_ids:
            # Use a correlated subquery to get the first scene image per story
            from sqlalchemy import and_

            # Get the earliest-generated scene image for each story
            scene_image_result = await self.session.execute(
                select(SceneImage.story_id, SceneImage.image_url)
                .where(SceneImage.story_id.in_(missing_ids))
                .order_by(SceneImage.story_id, SceneImage.generated_at.asc())
            )

            # Keep only the first image per story (ordering handles this)
            seen: set[uuid.UUID] = set()
            for row in scene_image_result:
                sid = row.story_id
                if sid not in seen:
                    seen.add(sid)
                    if row.image_url:
                        cover_map[sid] = row.image_url

        # Any story that still has no cover gets an empty string
        for sid in story_ids:
            cover_map.setdefault(sid, "")

        return cover_map

    # ------------------------------------------------------------------
    # Cover image
    # ------------------------------------------------------------------

    async def upload_cover_image(
        self,
        story_id: uuid.UUID,
        user_id: uuid.UUID,
        file_content: bytes,
        file_extension: str,
    ) -> Optional[Story]:
        """Upload a cover image for a story.

        Uploads the image to R2/MinIO and stores the object key
        (not the full URL) on the story record. The public URL is
        assembled at response time via `build_cover_public_url()`.

        Args:
            story_id: The story UUID.
            user_id: Must match the story owner.
            file_content: Raw image bytes.
            file_extension: Lowercase extension including dot (e.g., ".png").

        Returns:
            Updated Story, or None if not found / not owned.

        Raises:
            StorageError: If the upload fails.
        """
        story = await self.get_by_id(story_id, user_id=user_id)
        if story is None:
            return None

        if self._storage is None:
            self._storage = StorageService()

        object_key = await self._storage.upload_cover_image(
            story_id=story_id,
            file_content=file_content,
            file_extension=file_extension,
        )

        story.cover_image_url = object_key
        story.updated_at = datetime.now(timezone.utc)
        self.session.add(story)
        await self.session.commit()
        await self.session.refresh(story)
        return story

    async def generate_cover_image(
        self,
        story_id: uuid.UUID,
        user_id: uuid.UUID,
        gemini_adapter=None,  # Optional: GeminiAdapter for image generation
    ) -> Optional[Story]:
        """Auto-generate a cover image using AI.

        Builds a cinematic cover still prompt from the story's premise,
        genre, and character descriptions, then calls the image model
        adapter (Gemini). The resulting image is uploaded to R2/MinIO
        and the object key (not full URL) is stored on the story record.

        If the adapter returns a data URI (e.g., from Gemini Imagen),
        the base64 payload is extracted, decoded, and uploaded to
        object storage.

        Args:
            story_id: The story UUID.
            user_id: Must match the story owner.
            gemini_adapter: Optional GeminiAdapter for image generation.

        Returns:
            Updated Story with the cover object key, or None if not found.
        """
        story = await self.get_by_id(story_id, user_id=user_id)
        if story is None:
            return None

        if gemini_adapter is None:
            return story

        # Build a prompt dict compatible with BaseModelAdapter.generate_image()
        prompt = _build_cover_prompt_dict(story)

        try:
            result = await gemini_adapter.generate_image(prompt=prompt)
            raw_url = result.image_url if result else ""
        except Exception:
            return story

        if not raw_url:
            return story

        # If the adapter returned a data URI, extract bytes and upload to R2.
        # Otherwise use the URL directly (external providers may return HTTP URLs).
        object_key = await _persist_cover_to_storage(
            raw_url=raw_url,
            story_id=story_id,
            storage=self._storage,
        )

        story.cover_image_url = object_key
        story.updated_at = datetime.now(timezone.utc)
        self.session.add(story)
        await self.session.commit()
        await self.session.refresh(story)
        return story


def _build_cover_prompt_dict(story: Story) -> dict:
    """Build a Dramatix-format cover image prompt dict.

    Args:
        story: The story to build a prompt for.

    Returns:
        A prompt dict compatible with BaseModelAdapter.generate_image().
    """
    return {
        "type": "cover_image",
        "scene": {
            "setting": "Cinematic movie poster composition, dramatic lighting, "
                       "professional key art style",
            "mood": "dramatic, cinematic",
        },
        "characters": [],  # No character refs for cover — environment/atmosphere
        "style_hints": {
            "genre": story.genre or "Drama",
            "premise": (story.premise or "")[:300],
            "purpose": "story cover thumbnail, no text overlays",
        },
    }


# Pattern to detect data URIs (e.g., "data:image/png;base64,ABC123...")
_DATA_URI_PATTERN = re.compile(r"^data:image/(png|jpeg|jpg|webp);base64,")


async def _persist_cover_to_storage(
    raw_url: str,
    story_id: uuid.UUID,
    storage: Optional[StorageService] = None,
) -> str:
    """Ensure the cover image is stored in R2/MinIO.

    If the raw URL is a data URI (base64-encoded image, typically from
    Gemini Imagen), the bytes are extracted and uploaded to R2/MinIO,
    returning the object key. HTTP/HTTPS URLs are returned unchanged
    (these may be full URLs from external providers — they will be
    normalized at response time by `build_cover_public_url`).

    Args:
        raw_url: The URL returned by the AI adapter.
        story_id: The story UUID (used as storage key prefix).
        storage: Optional StorageService instance.

    Returns:
        The object key suitable for database storage.
    """
    match = _DATA_URI_PATTERN.match(raw_url)
    if not match:
        # Not a data URI — return the raw URL as-is.
        # For external providers, this may be a full HTTP URL which will
        # be treated as the object key and resolved at response time.
        return raw_url

    # Determine the file extension from the MIME type in the data URI
    mime_ext = match.group(1).lower()
    if mime_ext == "jpeg":
        extension = ".jpg"
    else:
        extension = f".{mime_ext}"

    try:
        # Extract base64 payload (everything after ";base64,")
        payload = raw_url.split(";base64,", 1)[1]
        image_bytes = base64.b64decode(payload)
    except Exception:
        # If decoding fails, fall back to the raw URL
        return raw_url

    if storage is None:
        storage = StorageService()

    try:
        object_key = await storage.upload_cover_image(
            story_id=story_id,
            file_content=image_bytes,
            file_extension=extension,
        )
        return object_key
    except Exception:
        # Upload failed — fall back to raw URL
        return raw_url
