"""Story parser service — AI batch story generation from free-form text.

Accepts a free-form story description and uses an LLM to parse it into
structured data: story metadata, characters, relationships, scenes, and
dialogue. All rows are created in a single database transaction.

No media is generated — only structural data. The user reviews and edits
the result, then triggers media generation per scene manually.
"""

import json
import uuid
from datetime import datetime, timezone
from typing import Optional

from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.base import BaseModelAdapter
from app.models.character import Character
from app.models.character_relationship import CharacterRelationship
from app.models.scene import Scene
from app.models.story import Story


# ---------------------------------------------------------------------------
# Parsed output type (not a SQLModel — used for intermediate representation)
# ---------------------------------------------------------------------------


class ParsedStory:
    """Container for the structured result of parsing free-form story text."""

    def __init__(self):
        self.story: Story | None = None
        self.characters: list[Character] = []
        self.relationships: list[CharacterRelationship] = []
        self.scenes: list[Scene] = []


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class StoryParserService:
    """Parses free-form story text into structured data via LLM.

    The LLM extracts story metadata, character profiles, relationships,
    and scene-by-scene dialogue. All entities are created in a single
    database transaction.
    """

    def __init__(self, session: AsyncSession):
        self.session = session

    async def parse_and_create(
        self,
        user_id: uuid.UUID,
        text: str,
        *,
        text_adapter: Optional[BaseModelAdapter] = None,
    ) -> ParsedStory:
        """Parse free-form story text and create all entities in a transaction.

        Args:
            user_id: The owning user's UUID.
            text: Free-form story description from the user.
            text_adapter: Text-capable AI adapter. If None, raises RuntimeError.

        Returns:
            A ParsedStory containing the created Story, Characters,
            CharacterRelationships, and Scenes.

        Raises:
            RuntimeError: If no text adapter is available.
            ValueError: If the LLM response cannot be parsed or is empty.
        """
        if text_adapter is None:
            raise RuntimeError(
                "No text generation adapter available. "
                "Story parsing requires a text-capable AI provider."
            )

        if not text or len(text.strip()) < 10:
            raise ValueError(
                "Story description is too short. "
                "Please provide at least a few sentences about your story."
            )

        # Build the AI prompt
        prompt = self._build_parse_prompt(text)

        # Generate via text adapter
        result = await text_adapter.generate_text(prompt)

        # Parse the response
        parsed_data = self._parse_result(result.text)

        # Create all entities in a single transaction
        parsed_story = await self._create_entities(
            user_id=user_id,
            parsed_data=parsed_data,
        )

        return parsed_story

    # ------------------------------------------------------------------
    # Prompt building
    # ------------------------------------------------------------------

    @staticmethod
    def _build_parse_prompt(text: str) -> str:
        """Build a structured prompt for the LLM to parse story text.

        The prompt requests a comprehensive JSON structure containing
        story metadata, characters, relationships, and scenes with
        full dialogue scripts.

        Args:
            text: The user's free-form story description.

        Returns:
            A formatted prompt string.
        """
        return (
            f"You are a world-class story editor and scriptwriter. "
            f"A user has described a story idea in their own words. "
            f"Your job is to parse their description into a complete, "
            f"well-structured story with characters, relationships, "
            f"scenes, and dialogue.\n\n"
            f"--- USER'S STORY IDEA ---\n{text}\n"
            f"--- END OF STORY IDEA ---\n\n"
            f"Analyze the user's description and extract the following "
            f"structured data. Be creative — if the user hasn't specified "
            f"something in detail, invent sensible defaults that fit the "
            f"story's tone and genre. The goal is a complete, producible "
            f"story blueprint.\n\n"
            f"Return a JSON object with this structure:\n"
            f"{{\n"
            f'  "story": {{\n'
            f'    "title": "A compelling title derived from the premise",\n'
            f'    "premise": "A 2-3 sentence summary of the story",\n'
            f'    "genre": "One of: Drama, Comedy, Adventure, Romance, '
            f'Mystery, Thriller, Sci-Fi, Fantasy, Historical",\n'
            f'    "audience": "One of: general, kids, teens, adults"\n'
            f"  }},\n"
            f'  "characters": [\n'
            f"    {{\n"
            f'      "name": "Full character name",\n'
            f'      "role": "protagonist, antagonist, supporting, etc.",\n'
            f'      "visual_description": "Detailed appearance: age, build, '
            f'hair, eyes, clothing style, body language (1-3 sentences)",\n'
            f'      "voice_description": "Voice quality: tone, accent, pitch, '
            f'pace (1-2 sentences)",\n'
            f'      "personality_traits": ["Trait1", "Trait2", "Trait3"]\n'
            f"    }}\n"
            f"  ],\n"
            f'  "relationships": [\n'
            f"    {{\n"
            f'      "from_character": "Exact character name from the characters list",\n'
            f'      "to_character": "Exact character name from the characters list",\n'
            f'      "description": "Concise dynamic description (e.g., mentors, '
            f'secretly admires, father and son, bitter rivals)"\n'
            f"    }}\n"
            f"  ],\n"
            f'  "scenes": [\n'
            f"    {{\n"
            f'      "title": "Scene title",\n'
            f'      "setting_description": "Location, time of day, lighting, '
            f'atmosphere (1-2 sentences)",\n'
            f'      "mood": "Emotional tone (e.g., tense, joyful, melancholic)",\n'
            f'      "characters_present": ["Exact character name 1", '
            f'"Exact character name 2"],\n'
            f'      "dialogue": [\n'
            f"        {{\n"
            f'          "speaker_name": "Exact character name",\n'
            f'          "line_text": "What they say",\n'
            f'          "emotion": "neutral|angry|sad|joyful|scared|'
            f'sarcastic|surprised|thoughtful|tense|playful|serious|'
            f'amused|confused|dismissive|pleading"\n'
            f"        }}\n"
            f"      ]\n"
            f"    }}\n"
            f"  ]\n"
            f"}}\n\n"
            f"Guidelines:\n"
            f"- Create 2-4 characters that are distinct and interesting.\n"
            f"- Define at least one relationship per meaningful character pair.\n"
            f"- Create 1-3 scenes that tell a coherent story arc.\n"
            f"- Each scene should have 2-8 dialogue lines minimum.\n"
            f"- Dialogue should feel natural and reveal character.\n"
            f"- Character names used in 'relationships' and 'characters_present' "
            f"and 'speaker_name' must match EXACTLY with names in the "
            f"'characters' array.\n"
            f"- If the user's description is very brief, expand it creatively "
            f"while staying faithful to their core idea.\n"
            f"- If the user's description is very detailed, include all "
            f"their specifics.\n\n"
            f"Return ONLY the JSON object, no other text."
        )

    # ------------------------------------------------------------------
    # Response parsing
    # ------------------------------------------------------------------

    @staticmethod
    def _parse_result(text: str) -> dict:
        """Parse the LLM response into a structured dictionary.

        Handles JSON wrapped in markdown code fences.

        Args:
            text: Raw LLM response text.

        Returns:
            Parsed JSON dictionary with story, characters, relationships,
            and scenes keys.

        Raises:
            ValueError: If the response cannot be parsed as JSON or
            is missing required keys.
        """
        cleaned = text.strip()

        # Strip markdown code fences if present
        if cleaned.startswith("```"):
            first_newline = cleaned.find("\n")
            if first_newline != -1:
                cleaned = cleaned[first_newline + 1 :]
            # Strip trailing backticks
            while cleaned.endswith("```"):
                cleaned = cleaned[:-3].rstrip()

        try:
            parsed = json.loads(cleaned)
        except json.JSONDecodeError as e:
            raise ValueError(
                f"Failed to parse story generation result as JSON: {e}. "
                f"Raw response: {text[:500]}..."
            )

        if not isinstance(parsed, dict):
            raise ValueError(
                f"Story generation result must be a JSON object. "
                f"Got: {type(parsed).__name__}"
            )

        # Validate required top-level keys
        required_keys = {"story", "characters", "scenes"}
        missing = required_keys - set(parsed.keys())
        if missing:
            raise ValueError(
                f"Story generation result is missing required keys: "
                f"{', '.join(sorted(missing))}. "
                f"Got: {list(parsed.keys())}"
            )

        # Validate sub-structures
        story_data = parsed.get("story", {})
        if not isinstance(story_data, dict) or not story_data.get("title"):
            raise ValueError(
                "Story generation did not produce a valid story with a title."
            )

        characters_data = parsed.get("characters", [])
        if not isinstance(characters_data, list) or len(characters_data) == 0:
            raise ValueError(
                "Story generation did not produce any characters. "
                "Please provide more detail about your story's cast."
            )

        scenes_data = parsed.get("scenes", [])
        if not isinstance(scenes_data, list) or len(scenes_data) == 0:
            raise ValueError(
                "Story generation did not produce any scenes. "
                "Please provide more detail about your story's plot."
            )

        # Ensure relationships key exists
        parsed.setdefault("relationships", [])

        return parsed

    # ------------------------------------------------------------------
    # Entity creation
    # ------------------------------------------------------------------

    async def _create_entities(
        self,
        user_id: uuid.UUID,
        parsed_data: dict,
    ) -> ParsedStory:
        """Create all entities from parsed data in a single transaction.

        Args:
            user_id: The owning user's UUID.
            parsed_data: The parsed JSON dictionary from the LLM.

        Returns:
            A ParsedStory with all created entities.
        """
        result = ParsedStory()
        now = datetime.now(timezone.utc)

        # 1. Create the Story
        story_data = parsed_data["story"]
        story = Story(
            user_id=user_id,
            title=story_data.get("title", "Untitled Story"),
            premise=story_data.get("premise", ""),
            genre=story_data.get("genre"),
            audience=story_data.get("audience"),
            status="draft",
        )
        self.session.add(story)
        await self.session.flush()  # Get story_id without committing
        result.story = story

        # 2. Create Characters — build name→ID map for relationship/scene refs
        characters_data = parsed_data.get("characters", [])
        name_to_id: dict[str, uuid.UUID] = {}

        for char_def in characters_data:
            character = Character(
                user_id=user_id,
                story_id=story.story_id,
                name=char_def.get("name", f"Character {len(result.characters) + 1}"),
                role=char_def.get("role"),
                visual_description=char_def.get("visual_description", ""),
                voice_description=char_def.get("voice_description", ""),
                personality_traits=char_def.get("personality_traits", []),
                is_cast_member=False,
            )
            self.session.add(character)
            await self.session.flush()  # Get character_id
            name_to_id[character.name] = character.character_id
            result.characters.append(character)

        # 3. Create Relationships
        relationships_data = parsed_data.get("relationships", [])

        for rel_def in relationships_data:
            from_name = rel_def.get("from_character", "")
            to_name = rel_def.get("to_character", "")
            description = rel_def.get("description", "")

            from_id = name_to_id.get(from_name)
            to_id = name_to_id.get(to_name)

            if from_id is None or to_id is None or from_id == to_id:
                continue  # Skip invalid or self-referential

            relationship = CharacterRelationship(
                story_id=story.story_id,
                from_character_id=from_id,
                to_character_id=to_id,
                description=description,
            )
            self.session.add(relationship)
            await self.session.flush()
            result.relationships.append(relationship)

        # 4. Create Scenes
        scenes_data = parsed_data.get("scenes", [])

        for idx, scene_def in enumerate(scenes_data):
            # Map character names to UUID strings for characters_present
            char_names_present = scene_def.get("characters_present", [])
            characters_present = [
                str(name_to_id[name])
                for name in char_names_present
                if name in name_to_id
            ]

            # Determine primary speaker and listener from dialogue
            dialogue_lines = scene_def.get("dialogue", [])
            primary_speaker: Optional[uuid.UUID] = None
            primary_listener: Optional[uuid.UUID] = None

            if dialogue_lines:
                # Count lines per speaker
                speaker_counts: dict[str, int] = {}
                for line in dialogue_lines:
                    speaker = line.get("speaker_name", "")
                    if speaker:
                        speaker_counts[speaker] = speaker_counts.get(speaker, 0) + 1

                # Primary speaker = most frequent speaker
                if speaker_counts:
                    primary_speaker_name = max(speaker_counts, key=speaker_counts.get)
                    primary_speaker = name_to_id.get(primary_speaker_name)

                    # Primary listener = second most frequent, or first different character
                    sorted_speakers = sorted(
                        speaker_counts.items(), key=lambda x: -x[1]
                    )
                    if len(sorted_speakers) > 1:
                        primary_listener = name_to_id.get(sorted_speakers[1][0])
                    elif characters_present:
                        # If only one speaker, pick the first other character present
                        for cid_str in characters_present:
                            cid = uuid.UUID(cid_str)
                            if cid != primary_speaker:
                                primary_listener = cid
                                break

            # Map dialogue lines
            dialogue_script = []
            for line in dialogue_lines:
                speaker_name = line.get("speaker_name", "")
                speaker_id = name_to_id.get(speaker_name)
                if speaker_id is None:
                    continue  # Skip lines for unknown speakers

                dialogue_script.append(
                    {
                        "speaker_id": str(speaker_id),
                        "line_text": line.get("line_text", ""),
                        "emotion": line.get(
                            "emotion", "neutral"
                        ),
                        "pause_before_ms": line.get("pause_before_ms", 0),
                        "pause_after_ms": line.get("pause_after_ms", 0),
                        "intensity": line.get("intensity", "medium"),
                    }
                )

            scene = Scene(
                story_id=story.story_id,
                index=idx,
                title=scene_def.get("title"),
                setting_description=scene_def.get("setting_description", ""),
                mood=scene_def.get("mood"),
                characters_present=characters_present,
                primary_speaker=primary_speaker,
                primary_listener=primary_listener,
                dialogue_script=dialogue_script,
                transition_in=scene_def.get("transition_in", "cut"),
                transition_out=scene_def.get("transition_out", "cut"),
                estimated_duration_sec=max(
                    30, len(dialogue_script) * 8
                ),  # ~8 seconds per line minimum
            )
            self.session.add(scene)
            await self.session.flush()
            result.scenes.append(scene)

        # Commit everything
        await self.session.commit()

        # Refresh all entities to get full state
        await self.session.refresh(story)
        for c in result.characters:
            await self.session.refresh(c)
        for r in result.relationships:
            await self.session.refresh(r)
        for s in result.scenes:
            await self.session.refresh(s)

        return result
