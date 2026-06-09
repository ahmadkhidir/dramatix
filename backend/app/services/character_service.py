"""Character service — CRUD for characters and reference images.

All business logic for characters lives here. Route handlers
are thin — validate input, call service, return response.

Reference image upload uses R2/MinIO via StorageService.
Auto-generation uses the Gemini image model adapter.
"""

import base64
import json
import re
import uuid
from datetime import datetime, timezone
from io import BytesIO
from typing import Optional, Sequence

import httpx
from sqlalchemy import func, select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.base import BaseModelAdapter
from app.config import settings
from app.models.character import Character
from app.models.character_ref import CharacterRef
from app.services.storage import StorageService, StorageError

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

MAX_CHARACTERS_PER_STORY = 4
MAX_REFS_PER_CHARACTER = 1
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
    # AI Character Generation
    # ------------------------------------------------------------------

    async def generate_characters(
        self,
        story_id: uuid.UUID,
        user_id: uuid.UUID,
        *,
        premise: str,
        genre: Optional[str] = None,
        count: int = 2,
        text_adapter: Optional[BaseModelAdapter] = None,
    ) -> list[Character]:
        """Auto-generate characters from a story premise using AI.

        Builds a structured prompt describing the story and requests
        the LLM to generate a cast of characters with names, visual
        descriptions, voice profiles, and personality traits.

        Args:
            story_id: The story to cast the generated characters into.
            user_id: The owning user's UUID.
            premise: Story premise text used to drive character design.
            genre: Optional genre hint.
            count: Number of characters to generate (1-4, default 2).
            text_adapter: Text-capable AI adapter. If None, raises RuntimeError.

        Returns:
            List of newly created Character objects.

        Raises:
            RuntimeError: If no text adapter is available.
            ValueError: If the prompt generation fails or response is invalid.
        """
        if text_adapter is None:
            raise RuntimeError(
                "No text generation adapter available. "
                "Character auto-generation requires a text-capable AI provider."
            )

        # Enforce count limits
        count = max(1, min(count, MAX_CHARACTERS_PER_STORY))

        # Check how many characters the story already has
        existing_count = await self._count_by_story(story_id)
        available_slots = MAX_CHARACTERS_PER_STORY - existing_count
        if available_slots <= 0:
            raise ValueError(
                f"Story already has the maximum of {MAX_CHARACTERS_PER_STORY} "
                f"characters (MVP limit). Remove some characters first."
            )

        count = min(count, available_slots)

        # Build the AI prompt
        prompt = self._build_generate_characters_prompt(premise, genre, count)

        # Generate via text adapter
        result = await text_adapter.generate_text(prompt)

        # Parse the response into character definitions
        char_defs = self._parse_character_generation_result(result.text)

        # Create characters
        characters: list[Character] = []
        for char_def in char_defs[:count]:
            character = Character(
                user_id=user_id,
                story_id=story_id,
                name=char_def.get("name", f"Character {len(characters) + 1}"),
                role=char_def.get("role"),
                visual_attributes=char_def.get("visual_attributes", {}),
                voice_attributes=char_def.get("voice_attributes", {}),
                personality_traits=char_def.get("personality_traits", []),
                speech_patterns=char_def.get("speech_patterns", {}),
                relationships=char_def.get("relationships", []),
                is_cast_member=False,
            )
            self.session.add(character)
            characters.append(character)

        await self.session.commit()
        for c in characters:
            await self.session.refresh(c)

        return characters

    @staticmethod
    def _build_generate_characters_prompt(
        premise: str,
        genre: Optional[str],
        count: int,
    ) -> str:
        """Build a prompt for the LLM to generate characters from a story premise.

        Args:
            premise: Story premise text.
            genre: Optional genre hint.
            count: Number of characters to request.

        Returns:
            A formatted prompt string.
        """
        genre_hint = f" Genre: {genre}." if genre else ""

        return (
            f"You are a casting director for a dialogue-driven short video story."
            f"{genre_hint}\n\n"
            f"Story premise: {premise}\n\n"
            f"Create exactly {count} distinct characters for this story. "
            f"For each character, provide:\n"
            f'- name: A realistic, memorable name\n'
            f'- role: Their role in the story (e.g., "Protagonist", "Antagonist", '
            f'"Supporting", "Love Interest", "Mentor")\n'
            f"- visual_attributes: A JSON object with appearance (description of "
            f"physical look, age, build, hair, eyes, typical clothing style), style "
            f"(visual aesthetic), and body_language (posture, gestures, movement)\n"
            f"- voice_attributes: A JSON object with tone (warm, sharp, soft, "
            f"booming, raspy, melodic, etc.), accent (American, British, etc.), "
            f"pitch (low/medium/high), and pace (slow/medium/fast)\n"
            f"- personality_traits: An array of 3-5 single-word traits "
            f"(e.g., Confident, Sarcastic, Nurturing, Cunning, Impulsive)\n"
            f"- speech_patterns: A JSON object with style (how they talk: formal, "
            f"casual, verbose, terse, etc.) and catchphrases (array of 1-2 "
            f"signature phrases they might say)\n"
            f"- relationships: An array of objects, each with character (name of "
            f"the other character) and description (how they relate)\n\n"
            f"Make characters distinct from each other — varied appearances, "
            f"contrasting personalities, complementary roles.\n\n"
            f"Format your response as a JSON array of character objects. "
            f"Example:\n"
            f'[{{"name": "Detective Mara Voss", "role": "Protagonist",'
            f'"visual_attributes": {{"appearance": "Tall woman in her 40s, '
            f'sharp green eyes, short silver-streaked black hair, athletic build", '
            f'"style": "Worn leather jacket, practical boots", '
            f'"body_language": "Measured movements, intense eye contact"}}, '
            f'"voice_attributes": {{"tone": "Sharp", "accent": "American", '
            f'"pitch": "medium", "pace": "fast"}}, '
            f'"personality_traits": ["Confident", "Sarcastic", "Impulsive", '
            f'"Cunning"], "speech_patterns": {{"style": "Terse, clipped sentences", '
            f'"catchphrases": ["The evidence never lies."]}}, '
            f'"relationships": [{{"character": "Leo", '
            f'"description": "Reluctant partner, grudging respect"}}]}}]\n\n'
            f"Return ONLY the JSON array, no other text."
        )

    @staticmethod
    def _parse_character_generation_result(text: str) -> list[dict]:
        """Parse the LLM response into a list of character definitions.

        Handles JSON wrapped in markdown code fences.

        Args:
            text: Raw LLM response text.

        Returns:
            List of dicts with character fields.

        Raises:
            ValueError: If the response cannot be parsed as JSON.
        """
        cleaned = text.strip()

        # Strip markdown code fences if present
        if cleaned.startswith("```"):
            first_newline = cleaned.find("\n")
            if first_newline != -1:
                cleaned = cleaned[first_newline + 1:]
            if cleaned.endswith("```"):
                cleaned = cleaned[:-3]
            cleaned = cleaned.strip()

        try:
            parsed = json.loads(cleaned)
        except json.JSONDecodeError as e:
            raise ValueError(
                f"Failed to parse character generation result as JSON: {e}. "
                f"Raw response: {text[:300]}..."
            )

        if not isinstance(parsed, list):
            raise ValueError(
                f"Character generation result must be a JSON array. "
                f"Got: {type(parsed).__name__}"
            )

        return parsed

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

        Enforces the max-3-per-character limit (MVP).

        Args:
            character_id: The character UUID.
            image_url: URL to the image in object storage.
            image_type: One of portrait, full_body, expression_sheet, action_pose.
            generated_by: user_uploaded or system_generated.

        Returns:
            The created CharacterRef.

        Raises:
            ValueError: If the character already has a reference image.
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

        Validates file extension, uploads to object storage via
        StorageService, then persists the CharacterRef record.

        Args:
            character_id: The character UUID.
            file_data: Raw image bytes.
            filename: Original filename (used to derive extension).
            image_type: One of portrait, full_body, expression_sheet, action_pose.

        Returns:
            The created CharacterRef.

        Raises:
            ValueError: If file format is unsupported.
            StorageError: If the upload to R2/MinIO fails.
        """
        # Validate file extension
        ext = self._get_extension(filename)
        if ext not in ALLOWED_IMAGE_EXTENSIONS:
            raise ValueError(
                f"Unsupported image format '{ext}'. "
                f"Allowed: {', '.join(ALLOWED_IMAGE_EXTENSIONS)}"
            )

        # Upload to R2/MinIO
        storage = StorageService()
        object_key = await storage.upload_character_ref(
            character_id=character_id,
            file_content=file_data,
            file_extension=ext,
        )

        # Persist the reference record
        return await self.add_reference_image(
            character_id=character_id,
            image_url=object_key,
            image_type=image_type,
            generated_by="user_uploaded",
        )

    async def generate_ref_image(
        self,
        character_id: uuid.UUID,
        *,
        image_type: str = "portrait",
        image_adapter: Optional[BaseModelAdapter] = None,
    ) -> CharacterRef:
        """Auto-generate a reference image using AI and upload to R2/MinIO.

        Builds an image generation prompt from the character's visual
        attributes, calls the provided image model adapter, uploads the
        result to object storage, and creates a CharacterRef record.

        Args:
            character_id: The character UUID.
            image_type: Desired reference image type (portrait, full_body, etc.).
            image_adapter: Image-capable AI adapter. If None, raises RuntimeError.

        Returns:
            The created CharacterRef with the generated image URL.

        Raises:
            RuntimeError: If no image adapter is provided or generation fails.
            ValueError: If the character is not found.
        """
        if image_adapter is None:
            raise RuntimeError(
                "No image generation adapter available. "
                "Ref image auto-generation requires an image-capable AI provider."
            )

        # Load the character to get visual attributes
        character = await self.get_by_id(character_id)
        if character is None:
            raise ValueError(f"Character {character_id} not found.")

        # Build the generation prompt from character data
        prompt = self._build_ref_image_prompt(character, image_type)

        # Generate the image via the adapter
        result = await image_adapter.generate_image(prompt)

        if not result.image_url:
            raise RuntimeError("Image generation returned an empty result.")

        # Extract image bytes from the result (data URI or URL)
        image_bytes = await self._extract_image_bytes(result)

        # Upload to R2/MinIO
        storage = StorageService()
        object_key = await storage.upload_character_ref(
            character_id=character_id,
            file_content=image_bytes,
            file_extension=".png",
        )

        # Persist the reference record
        return await self.add_reference_image(
            character_id=character_id,
            image_url=object_key,
            image_type=image_type,
            generated_by="system_generated",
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

    @staticmethod
    def _build_ref_image_prompt(character: Character, image_type: str) -> dict:
        """Build an image generation prompt from a character's visual attributes.

        Constructs a cinematic portrait/character still prompt suitable
        for the image model adapter.

        Args:
            character: The Character entity with visual attributes.
            image_type: Type of reference image (e.g., portrait, full_body).

        Returns:
            A structured prompt dict compatible with BaseModelAdapter.generate_image.
        """
        visuals = character.visual_attributes or {}

        # Gather all visual description pieces
        appearance = visuals.get("appearance", visuals.get("description", ""))
        style = visuals.get("style", "")
        body_language = visuals.get("body_language", "")

        description_parts: list[str] = []
        if appearance:
            description_parts.append(appearance)
        if style:
            description_parts.append(f"Dressed in {style}")
        if body_language:
            description_parts.append(f"Body language: {body_language}")

        description = " ".join(description_parts) if description_parts else (
            f"A character named {character.name}"
        )

        return {
            "scene": {
                "setting": {
                    "location": "character portrait studio",
                    "atmosphere": "cinematic lighting",
                },
                "mood": character.voice_attributes.get("tone", "neutral"),
            },
            "characters": [
                {
                    "name": character.name,
                    "visual_attributes": {
                        "appearance": description,
                    },
                }
            ],
            "description": (
                f"Character reference {image_type} for {character.name}. "
                f"{description}. Cinematic quality, dramatic lighting, "
                f"high detail, professional character design sheet."
            ),
        }

    @staticmethod
    async def _extract_image_bytes(result) -> bytes:
        """Extract raw image bytes from an ImageResult.

        Handles both data URIs (base64-embedded) and remote URLs.
        For data URIs, decodes the base64 portion. For URLs,
        downloads the image via HTTP.

        Args:
            result: An ImageResult from a model adapter.

        Returns:
            Raw image bytes.

        Raises:
            RuntimeError: If the image cannot be decoded or fetched.
        """
        image_url = result.image_url

        if not image_url:
            raise RuntimeError("Image result has no URL.")

        # Handle data URIs: data:image/png;base64,<base64-data>
        if image_url.startswith("data:"):
            match = re.search(r"base64,(.+)", image_url, re.DOTALL)
            if not match:
                raise RuntimeError("Could not extract base64 data from data URI.")
            return base64.b64decode(match.group(1))

        # Handle remote URLs — download the image
        async with httpx.AsyncClient() as client:
            response = await client.get(image_url, timeout=30.0)
            response.raise_for_status()
            return response.content
