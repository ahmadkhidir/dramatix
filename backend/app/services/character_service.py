"""Character service — CRUD for characters and reference images.

All business logic for characters lives here. Route handlers
are thin — validate input, call service, return response.

Reference image upload and auto-generation are stubbed for
MVP; actual AI integration comes in Slice 1.7 (Prompt Engine)
and Slice 1.8 (Stage 1: Scene Image Generation).
"""

import uuid
from datetime import datetime, timezone
from io import BytesIO
from typing import Optional, Sequence

from sqlalchemy import func, select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.config import settings
from app.models.character import Character
from app.models.character_ref import CharacterRef

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

MAX_CHARACTERS_PER_STORY = 4
MAX_REFS_PER_CHARACTER = 3
ALLOWED_IMAGE_TYPES = {"portrait", "full_body", "expression_sheet", "action_pose"}
ALLOWED_IMAGE_EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp"}


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class CharacterService:
    """CRUD and query operations for Character entities."""

    def __init__(self, session: AsyncSession):
        self.session = session

    # ------------------------------------------------------------------
    # Character CRUD
    # ------------------------------------------------------------------

    async def create(
        self,
        user_id: uuid.UUID,
        *,
        name: str,
        story_id: Optional[uuid.UUID] = None,
        role: Optional[str] = None,
        visual_attributes: Optional[dict] = None,
        voice_attributes: Optional[dict] = None,
        personality_traits: Optional[list] = None,
        speech_patterns: Optional[dict] = None,
        relationships: Optional[list] = None,
        is_cast_member: bool = False,
    ) -> Character:
        """Create a new character.

        If story_id is provided, enforces the 4-character-per-story MVP limit.

        Args:
            user_id: The owning user's UUID.
            name: Character name (required).
            story_id: Story to cast this character in (optional).
            role: Role descriptor.
            visual_attributes: Appearance details.
            voice_attributes: Voice profile.
            personality_traits: Trait label list.
            speech_patterns: Speech style details.
            relationships: Character relationship info.
            is_cast_member: Whether saved to the reusable cast library.

        Returns:
            The created Character.

        Raises:
            ValueError: If story's character limit would be exceeded.
        """
        # Enforce per-story character limit
        if story_id is not None:
            count = await self._count_by_story(story_id)
            if count >= MAX_CHARACTERS_PER_STORY:
                raise ValueError(
                    f"Story already has the maximum of {MAX_CHARACTERS_PER_STORY} "
                    f"characters (MVP limit)."
                )

        character = Character(
            user_id=user_id,
            story_id=story_id,
            name=name,
            role=role,
            visual_attributes=visual_attributes or {},
            voice_attributes=voice_attributes or {},
            personality_traits=personality_traits or [],
            speech_patterns=speech_patterns or {},
            relationships=relationships or [],
            is_cast_member=is_cast_member,
        )
        self.session.add(character)
        await self.session.commit()
        await self.session.refresh(character)
        return character

    async def get_by_id(
        self,
        character_id: uuid.UUID,
        user_id: Optional[uuid.UUID] = None,
    ) -> Optional[Character]:
        """Get a character by ID, optionally scoped to a user.

        Args:
            character_id: The character UUID.
            user_id: If provided, only return if owned by this user.

        Returns:
            Character if found, None otherwise.
        """
        filters = [Character.character_id == character_id]
        if user_id:
            filters.append(Character.user_id == user_id)

        result = await self.session.execute(select(Character).where(*filters))
        return result.scalars().first()

    async def list_by_story(
        self,
        story_id: uuid.UUID,
        user_id: Optional[uuid.UUID] = None,
    ) -> Sequence[Character]:
        """List characters belonging to a story.

        Args:
            story_id: The story UUID.
            user_id: Optional owner scope.

        Returns:
            List of Characters for the story.
        """
        filters = [Character.story_id == story_id]
        if user_id:
            filters.append(Character.user_id == user_id)

        result = await self.session.execute(
            select(Character)
            .where(*filters)
            .order_by(Character.created_at.asc())
        )
        return result.scalars().all()

    async def list_cast_library(
        self,
        user_id: uuid.UUID,
        *,
        search: Optional[str] = None,
        sort_by: str = "updated_at",
        sort_desc: bool = True,
        limit: int = 50,
        offset: int = 0,
    ) -> tuple[Sequence[Character], int]:
        """List characters saved to the user's cast library.

        Args:
            user_id: The owning user's UUID.
            search: Text search in character name.
            sort_by: Field to sort by.
            sort_desc: Sort descending if True.
            limit: Maximum results.
            offset: Pagination offset.

        Returns:
            Tuple of (characters, total_count).
        """
        filters = [
            Character.user_id == user_id,
            Character.is_cast_member.is_(True),
        ]

        # Count
        count_query = (
            select(func.count()).select_from(Character).where(*filters)
        )
        if search:
            count_query = count_query.where(
                Character.name.ilike(f"%{search}%")
            )
        total = (await self.session.execute(count_query)).scalar_one()

        # List
        list_query = select(Character).where(*filters)
        if search:
            list_query = list_query.where(
                Character.name.ilike(f"%{search}%")
            )

        sort_col = getattr(Character, sort_by, Character.updated_at)
        if sort_desc:
            list_query = list_query.order_by(sort_col.desc())
        else:
            list_query = list_query.order_by(sort_col.asc())

        list_query = list_query.offset(offset).limit(limit)
        characters = (await self.session.execute(list_query)).scalars().all()

        return characters, total

    async def count_by_story(
        self,
        story_id: uuid.UUID,
        user_id: Optional[uuid.UUID] = None,
    ) -> int:
        """Get the total count of characters per story (used in dashboard).

        Args:
            story_id: The story UUID.
            user_id: Optional owner scope.

        Returns:
            Aggregate character count per story.
        """
        filters = [Character.story_id == story_id]
        if user_id:
            filters.append(Character.user_id == user_id)

        result = await self.session.execute(
            select(func.count()).select_from(Character).where(*filters)
        )
        return result.scalar_one()

    async def update(
        self,
        character_id: uuid.UUID,
        user_id: uuid.UUID,
        **fields,
    ) -> Optional[Character]:
        """Update a character's fields. Only provided fields are changed.

        Args:
            character_id: The character UUID.
            user_id: Must match the owner.
            **fields: Character attributes to update.

        Returns:
            Updated Character, or None if not found / not owned.
        """
        character = await self.get_by_id(character_id, user_id=user_id)
        if character is None:
            return None

        for key, value in fields.items():
            if hasattr(character, key):
                setattr(character, key, value)

        character.updated_at = datetime.now(timezone.utc)
        self.session.add(character)
        await self.session.commit()
        await self.session.refresh(character)
        return character

    async def delete(
        self, character_id: uuid.UUID, user_id: uuid.UUID
    ) -> bool:
        """Hard-delete a character. Cascades to reference images.

        Args:
            character_id: The character UUID.
            user_id: Must match the owner.

        Returns:
            True if deleted, False if not found.
        """
        character = await self.get_by_id(character_id, user_id=user_id)
        if character is None:
            return False

        # Delete all reference images for this character
        await self._delete_all_refs(character_id)

        await self.session.delete(character)
        await self.session.commit()
        return True

    # ------------------------------------------------------------------
    # Reference Images
    # ------------------------------------------------------------------

    async def add_reference_image(
        self,
        character_id: uuid.UUID,
        *,
        image_url: str,
        image_type: str = "portrait",
        generated_by: str = "user_uploaded",
    ) -> CharacterRef:
        """Add a reference image to a character.

        Enforces the max-3-per-character limit.

        Args:
            character_id: The character UUID.
            image_url: URL to the image in object storage.
            image_type: One of portrait, full_body, expression_sheet, action_pose.
            generated_by: user_uploaded or system_generated.

        Returns:
            The created CharacterRef.

        Raises:
            ValueError: If the character already has 3 reference images.
            ValueError: If image_type is invalid.
        """
        if image_type not in ALLOWED_IMAGE_TYPES:
            raise ValueError(
                f"Invalid image_type '{image_type}'. "
                f"Must be one of: {', '.join(sorted(ALLOWED_IMAGE_TYPES))}"
            )

        # Check current count
        ref_count = await self._count_refs(character_id)
        if ref_count >= MAX_REFS_PER_CHARACTER:
            raise ValueError(
                f"Character already has {MAX_REFS_PER_CHARACTER} reference images "
                f"(maximum allowed)."
            )

        ref = CharacterRef(
            character_id=character_id,
            image_url=image_url,
            image_type=image_type,
            generated_by=generated_by,
        )
        self.session.add(ref)
        await self.session.commit()
        await self.session.refresh(ref)
        return ref

    async def remove_reference_image(
        self, ref_id: uuid.UUID, character_id: uuid.UUID
    ) -> bool:
        """Remove a reference image from a character.

        Args:
            ref_id: The reference image UUID.
            character_id: Must match the owning character.

        Returns:
            True if deleted, False if not found.
        """
        result = await self.session.execute(
            select(CharacterRef).where(
                CharacterRef.ref_id == ref_id,
                CharacterRef.character_id == character_id,
            )
        )
        ref = result.scalars().first()
        if ref is None:
            return False

        await self.session.delete(ref)
        await self.session.commit()
        return True

    async def list_refs(self, character_id: uuid.UUID) -> Sequence[CharacterRef]:
        """List all reference images for a character.

        Args:
            character_id: The character UUID.

        Returns:
            List of CharacterRef objects, ordered by creation time.
        """
        result = await self.session.execute(
            select(CharacterRef)
            .where(CharacterRef.character_id == character_id)
            .order_by(CharacterRef.created_at.asc())
        )
        return result.scalars().all()

    # ------------------------------------------------------------------
    # Upload helpers (stubbed for MVP)
    # ------------------------------------------------------------------

    async def upload_ref_image(
        self,
        character_id: uuid.UUID,
        *,
        file_data: bytes,
        filename: str,
        image_type: str = "portrait",
    ) -> CharacterRef:
        """Upload a reference image to R2/MinIO and create a CharacterRef.

        Stub implementation for MVP: stores a placeholder URL.
        Full R2/MinIO upload integration comes in a future slice when
        the S3 client is wired in.

        Args:
            character_id: The character UUID.
            file_data: Raw image bytes.
            filename: Original filename (used to derive extension).
            image_type: One of portrait, full_body, expression_sheet, action_pose.

        Returns:
            The created CharacterRef.

        Raises:
            ValueError: If file format is unsupported.
        """
        # Validate file extension
        ext = self._get_extension(filename)
        if ext not in ALLOWED_IMAGE_EXTENSIONS:
            raise ValueError(
                f"Unsupported image format '{ext}'. "
                f"Allowed: {', '.join(ALLOWED_IMAGE_EXTENSIONS)}"
            )

        # TODO (S-1.7/S-1.8): Integrate boto3/asyncio-boto to upload to R2/MinIO.
        # For now, store a placeholder URL referencing the local dev environment.
        ref_key = f"characters/{character_id}/refs/{uuid.uuid4()}{ext}"
        image_url = f"{settings.r2_public_url}/{ref_key}"

        return await self.add_reference_image(
            character_id=character_id,
            image_url=image_url,
            image_type=image_type,
            generated_by="user_uploaded",
        )

    async def generate_ref_image(
        self,
        character_id: uuid.UUID,
        *,
        image_type: str = "portrait",
    ) -> CharacterRef:
        """Auto-generate a reference image using AI.

        Stub implementation for MVP. The prompt builder and image model
        adapter will be wired in Slice 1.7 (Prompt Engine) and
        Slice 1.8 (Stage 1: Scene Image Generation).

        Args:
            character_id: The character UUID.
            image_type: Desired reference image type.

        Returns:
            The created CharacterRef.

        Raises:
            NotImplementedError: AI generation not yet available in MVP.
        """
        # TODO (S-1.7): Build prompt from character.visual_attributes.
        # TODO (S-1.8): Call image model adapter to generate the image.
        raise NotImplementedError(
            "Auto-generated reference images will be available in a future update."
        )

    # ------------------------------------------------------------------
    # Internal helpers
    # ------------------------------------------------------------------

    async def _count_by_story(self, story_id: uuid.UUID) -> int:
        """Count characters in a story."""
        result = await self.session.execute(
            select(func.count())
            .select_from(Character)
            .where(Character.story_id == story_id)
        )
        return result.scalar_one()

    async def _count_refs(self, character_id: uuid.UUID) -> int:
        """Count reference images for a character."""
        result = await self.session.execute(
            select(func.count())
            .select_from(CharacterRef)
            .where(CharacterRef.character_id == character_id)
        )
        return result.scalar_one()

    async def _delete_all_refs(self, character_id: uuid.UUID) -> None:
        """Delete all reference images for a character."""
        refs = await self.list_refs(character_id)
        for ref in refs:
            await self.session.delete(ref)

    @staticmethod
    def _get_extension(filename: str) -> str:
        """Extract the lowercase file extension from a filename."""
        dot = filename.rfind(".")
        if dot == -1:
            return ""
        return filename[dot:].lower()
