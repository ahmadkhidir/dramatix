"""Character relationship service — CRUD and AI auto-generation for relationship edges.

All business logic for character relationships lives here. Relationships
are directional, story-scoped edges between two characters with a
free-text description of the dynamic.

See docs/Dramatix/schema.md for the canonical JSON Schema definition.
"""

import json
import uuid
from typing import Optional, Sequence

from sqlalchemy import func, select
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.base import BaseModelAdapter
from app.models.character import Character
from app.models.character_relationship import CharacterRelationship


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class CharacterRelationshipService:
    """CRUD and query operations for CharacterRelationship entities."""

    def __init__(self, session: AsyncSession):
        self.session = session

    # ------------------------------------------------------------------
    # CRUD
    # ------------------------------------------------------------------

    async def create(
        self,
        story_id: uuid.UUID,
        from_character_id: uuid.UUID,
        to_character_id: uuid.UUID,
        description: str,
    ) -> CharacterRelationship:
        """Create a directional relationship between two characters.

        Args:
            story_id: The story UUID (relationships are story-scoped).
            from_character_id: Subject character UUID.
            to_character_id: Target character UUID.
            description: Free-text description of the dynamic (max 500 chars).

        Returns:
            The created CharacterRelationship.

        Raises:
            ValueError: If the relationship already exists (unique constraint).
            ValueError: If from and to characters are the same.
        """
        if from_character_id == to_character_id:
            raise ValueError("A character cannot have a relationship with itself.")

        relationship = CharacterRelationship(
            story_id=story_id,
            from_character_id=from_character_id,
            to_character_id=to_character_id,
            description=description,
        )
        self.session.add(relationship)

        try:
            await self.session.commit()
            await self.session.refresh(relationship)
        except Exception as exc:
            await self.session.rollback()
            # Check for unique constraint violation
            error_str = str(exc).lower()
            if "unique" in error_str or "uq_character_relationships" in error_str:
                raise ValueError(
                    "This relationship already exists between these two characters."
                ) from exc
            raise

        return relationship

    async def get_by_id(
        self,
        relationship_id: uuid.UUID,
    ) -> Optional[CharacterRelationship]:
        """Get a relationship by ID.

        Args:
            relationship_id: The relationship UUID.

        Returns:
            CharacterRelationship if found, None otherwise.
        """
        result = await self.session.execute(
            select(CharacterRelationship).where(
                CharacterRelationship.relationship_id == relationship_id
            )
        )
        return result.scalars().first()

    async def list_by_story(
        self,
        story_id: uuid.UUID,
    ) -> Sequence[CharacterRelationship]:
        """List all relationships for a story.

        Args:
            story_id: The story UUID.

        Returns:
            List of CharacterRelationship objects, ordered by creation time.
        """
        result = await self.session.execute(
            select(CharacterRelationship)
            .where(CharacterRelationship.story_id == story_id)
            .order_by(CharacterRelationship.created_at.asc())
        )
        return result.scalars().all()

    async def list_by_character(
        self,
        character_id: uuid.UUID,
    ) -> Sequence[CharacterRelationship]:
        """List all relationships where a character is the subject (from).

        Args:
            character_id: The character UUID.

        Returns:
            List of CharacterRelationship objects where this character is the source.
        """
        result = await self.session.execute(
            select(CharacterRelationship)
            .where(CharacterRelationship.from_character_id == character_id)
            .order_by(CharacterRelationship.created_at.asc())
        )
        return result.scalars().all()

    async def count_by_story(
        self,
        story_id: uuid.UUID,
    ) -> int:
        """Count relationships in a story.

        Args:
            story_id: The story UUID.

        Returns:
            Relationship count.
        """
        result = await self.session.execute(
            select(func.count())
            .select_from(CharacterRelationship)
            .where(CharacterRelationship.story_id == story_id)
        )
        return result.scalar_one()

    async def update(
        self,
        relationship_id: uuid.UUID,
        description: str,
    ) -> Optional[CharacterRelationship]:
        """Update a relationship's description.

        Args:
            relationship_id: The relationship UUID.
            description: New description text.

        Returns:
            Updated CharacterRelationship, or None if not found.
        """
        relationship = await self.get_by_id(relationship_id)
        if relationship is None:
            return None

        relationship.description = description
        self.session.add(relationship)
        await self.session.commit()
        await self.session.refresh(relationship)
        return relationship

    async def delete(
        self,
        relationship_id: uuid.UUID,
    ) -> bool:
        """Delete a relationship.

        Args:
            relationship_id: The relationship UUID.

        Returns:
            True if deleted, False if not found.
        """
        relationship = await self.get_by_id(relationship_id)
        if relationship is None:
            return False

        await self.session.delete(relationship)
        await self.session.commit()
        return True

    async def delete_all_for_story(
        self,
        story_id: uuid.UUID,
    ) -> int:
        """Delete all relationships for a story (used when regenerating).

        Args:
            story_id: The story UUID.

        Returns:
            Number of deleted relationships.
        """
        result = await self.session.execute(
            select(CharacterRelationship).where(
                CharacterRelationship.story_id == story_id
            )
        )
        relationships = result.scalars().all()
        count = len(relationships)
        for rel in relationships:
            await self.session.delete(rel)
        await self.session.commit()
        return count

    # ------------------------------------------------------------------
    # AI Auto-Generate Relationships
    # ------------------------------------------------------------------

    async def auto_generate(
        self,
        story_id: uuid.UUID,
        *,
        premise: str,
        characters: Sequence[Character],
        text_adapter: Optional[BaseModelAdapter] = None,
    ) -> list[CharacterRelationship]:
        """Auto-generate relationships between characters from a story premise.

        Builds a structured prompt with the story premise and character
        profiles, then asks the LLM to define plausible relationships.
        Existing relationships for this story are replaced.

        Args:
            story_id: The story UUID.
            premise: Story premise text.
            characters: List of Character objects in the story.
            text_adapter: Text-capable AI adapter. If None, raises RuntimeError.

        Returns:
            List of newly created CharacterRelationship objects.

        Raises:
            RuntimeError: If no text adapter is available.
            ValueError: If fewer than 2 characters exist.
        """
        if text_adapter is None:
            raise RuntimeError(
                "No text generation adapter available. "
                "Relationship auto-generation requires a text-capable AI provider."
            )

        if len(characters) < 2:
            raise ValueError(
                "At least 2 characters are required to define relationships."
            )

        # Delete existing relationships for this story
        await self.delete_all_for_story(story_id)

        # Build the AI prompt
        prompt = self._build_auto_generate_prompt(premise, characters)

        # Generate via text adapter
        result = await text_adapter.generate_text(prompt)

        # Parse the response into relationship definitions
        rel_defs = self._parse_auto_generate_result(result.text)

        # Build a name-to-ID lookup for the characters
        name_to_id: dict[str, uuid.UUID] = {c.name: c.character_id for c in characters}

        # Create relationships
        relationships: list[CharacterRelationship] = []
        for rel_def in rel_defs:
            from_name = rel_def.get("from_character", "")
            to_name = rel_def.get("to_character", "")
            description = rel_def.get("description", "")

            from_id = name_to_id.get(from_name)
            to_id = name_to_id.get(to_name)

            if from_id is None or to_id is None:
                continue  # Skip if character name not found
            if from_id == to_id:
                continue  # Skip self-relationships

            try:
                relationship = await self.create(
                    story_id=story_id,
                    from_character_id=from_id,
                    to_character_id=to_id,
                    description=description,
                )
                relationships.append(relationship)
            except ValueError:
                continue  # Skip duplicates

        return relationships

    @staticmethod
    def _build_auto_generate_prompt(
        premise: str,
        characters: Sequence[Character],
    ) -> str:
        """Build a prompt for the LLM to generate relationships.

        Args:
            premise: Story premise text.
            characters: List of Character objects with their details.

        Returns:
            A formatted prompt string.
        """
        char_list = "\n".join(
            f'- {c.name}: {c.role or "Unspecified role"}. '
            f'Visual: {c.visual_description or "Not described"}. '
            f'Personality: {", ".join(c.personality_traits) if c.personality_traits else "Not defined"}.'
            for c in characters
        )

        return (
            f"You are a drama coach defining character dynamics for a dialogue-driven story.\n\n"
            f"Story premise: {premise}\n\n"
            f"Characters:\n{char_list}\n\n"
            f"Define the relationships between these characters. "
            f"For each plausible dynamic pair, provide:\n"
            f'- from_character: The name of the character who holds this perspective\n'
            f'- to_character: The name of the targeted character\n'
            f'- description: A concise description of the dynamic from the source\'s '
            f'perspective (e.g., "mentors", "secretly admires", "father and son", '
            f'"bitter rivals", "reluctant allies")\n\n'
            f"Consider all plausible character pairs. Relationships are directional — "
            f"the dynamic from A to B may differ from B to A.\n\n"
            f"Format your response as a JSON array of objects. Example:\n"
            f'[{{\"from_character": "Detective Mara Voss", '
            f'"to_character": "Leo", '
            f'"description": "Reluctant partner, grudging respect"}},'
            f"{{\"from_character\": \"Leo\", "
            f'"to_character": "Detective Mara Voss", '
            f'"description": "Intimidated by her intensity"}}]\n\n'
            f"Return ONLY the JSON array, no other text."
        )

    @staticmethod
    def _parse_auto_generate_result(text: str) -> list[dict]:
        """Parse the LLM response into a list of relationship definitions.

        Handles JSON wrapped in markdown code fences.

        Args:
            text: Raw LLM response text.

        Returns:
            List of dicts with from_character, to_character, description.

        Raises:
            ValueError: If the response cannot be parsed as JSON.
        """
        cleaned = text.strip()

        # Strip markdown code fences if present
        if cleaned.startswith("```"):
            first_newline = cleaned.find("\n")
            if first_newline != -1:
                cleaned = cleaned[first_newline + 1 :]
            if cleaned.endswith("```"):
                cleaned = cleaned[:-3]
            cleaned = cleaned.strip()

        try:
            parsed = json.loads(cleaned)
        except json.JSONDecodeError as e:
            raise ValueError(
                f"Failed to parse relationship generation result as JSON: {e}. "
                f"Raw response: {text[:300]}..."
            )

        if not isinstance(parsed, list):
            raise ValueError(
                f"Relationship generation result must be a JSON array. "
                f"Got: {type(parsed).__name__}"
            )

        return parsed
