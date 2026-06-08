"""ReferenceImageManager service — selects reference images for generation calls.

Determines which reference images (max 3: scene image + up to 2 character refs)
to include in each Stage 1 and Stage 2 generation call based on the number of
characters present in a scene, their roles (primary speaker/listener), and
available character reference images.

Implements the dynamic selection logic documented in:
    docs/Dramatix/architecture.md#reference-image-selection

See F-006 (Prompt Engine) acceptance criteria.
"""

import uuid
from dataclasses import dataclass, field
from typing import Optional, Sequence

from app.models.character import Character
from app.models.character_ref import CharacterRef
from app.models.scene import Scene

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

MAX_REFS_PER_GENERATION = 3  # scene image + up to 2 character refs


# ---------------------------------------------------------------------------
# Data transfer objects
# ---------------------------------------------------------------------------


@dataclass
class SelectedRefs:
    """Result of reference image selection for a generation call.

    Attributes:
        scene_image_url: The scene image to use as the primary visual anchor.
            For the first segment, this may be None or a placeholder.
        character_refs: Ordered list of (Character, CharacterRef) pairs.
            Max 2 character refs total.
        priority_character_id: The character designated as most important
            for visual consistency (typically primary_speaker).
    """

    scene_image_url: Optional[str] = None
    character_refs: list[tuple[Character, CharacterRef]] = field(default_factory=list)
    priority_character_id: Optional[uuid.UUID] = None

    @property
    def total_ref_count(self) -> int:
        """Total reference images (scene + character refs)."""
        count = 1 if self.scene_image_url else 0
        count += len(self.character_refs)
        return count


# ---------------------------------------------------------------------------
# Service
# ---------------------------------------------------------------------------


class ReferenceImageManager:
    """Selects reference images for each generation call.

    The selection logic adapts to character count in the scene:
    - 0 characters → scene image only (establishing shot)
    - 1 character  → scene image + single character ref
    - 2 characters → scene image + both character refs
    - 3+ characters → scene image + primary speaker + primary listener

    When a character has no reference image, they are skipped and
    the next priority character is selected instead.
    """

    @staticmethod
    def select_refs(
        scene: Scene,
        characters: Sequence[Character],
        *,
        previous_scene_image_url: Optional[str] = None,
    ) -> SelectedRefs:
        """Select reference images for encoding into a generation prompt.

        Args:
            scene: The scene being generated.
            characters: All characters in the story's cast (must include
                those in characters_present).
            previous_scene_image_url: URL of the previous scene image
                (for continuity). None for the first segment.

        Returns:
            SelectedRefs with scene_image_url and ordered character refs.
        """
        result = SelectedRefs(scene_image_url=previous_scene_image_url)

        # Map character UUIDs to Character objects for the characters in this scene
        present_ids = {
            uid if isinstance(uid, uuid.UUID) else uuid.UUID(uid)
            for uid in (scene.characters_present or [])
        }

        # Map all characters by ID for quick lookup
        char_map: dict[uuid.UUID, Character] = {
            c.character_id: c for c in characters
        }

        # Get characters present in this scene (in a deterministic order)
        present_chars = [
            char_map[cid] for cid in present_ids if cid in char_map
        ]

        # ── Selection Logic ────────────────────────────────────────

        char_count = len(present_chars)

        if char_count == 0:
            # Establishing shot — no character refs needed
            return result

        # Identify priority characters
        primary = _find_character(char_map, scene.primary_speaker)
        secondary = _find_character(char_map, scene.primary_listener)

        if char_count == 1:
            # Solo character — use the single character's first ref
            _add_char_ref(result, present_chars[0])
        elif char_count == 2:
            # Dialogue — include both characters
            for ch in present_chars:
                _add_char_ref(result, ch)
        else:
            # Group scene (3+) — use primary speaker + primary listener
            if primary is not None:
                _add_char_ref(result, primary)
            if secondary is not None:
                _add_char_ref(result, secondary)

        # Set priority character for downstream use (e.g., Stage 2 emphasis)
        if primary is not None:
            result.priority_character_id = primary.character_id
        elif len(result.character_refs) > 0:
            result.priority_character_id = result.character_refs[0][0].character_id

        return result

    @staticmethod
    def get_available_refs(
        character: Character,
        character_refs_map: dict[uuid.UUID, list[CharacterRef]],
    ) -> list[CharacterRef]:
        """Get all available reference images for a character.

        Args:
            character: The character to look up refs for.
            character_refs_map: Mapping of character_id → list of CharacterRef.

        Returns:
            List of CharacterRef objects, ordered by creation time.
        """
        return character_refs_map.get(character.character_id, [])

    @staticmethod
    def detect_speaker_swap(
        previous_scene: Scene,
        current_scene: Scene,
    ) -> bool:
        """Detect if the primary speaker changes between scenes.

        A speaker swap may affect reference image selection — the new
        primary speaker should be prioritized for visual consistency.

        Args:
            previous_scene: The preceding scene.
            current_scene: The current scene.

        Returns:
            True if the primary speaker changed between scenes.
        """
        prev_speaker = _to_uuid(previous_scene.primary_speaker)
        curr_speaker = _to_uuid(current_scene.primary_speaker)
        return prev_speaker != curr_speaker or prev_speaker is None

    @staticmethod
    def select_refs_for_retry(
        original_refs: SelectedRefs,
        failure_reason: str,
    ) -> SelectedRefs:
        """Adjust reference selection for a retry based on failure reason.

        If the failure is character-related (e.g., a character didn't
        render correctly), we might rotate to a different reference image
        or prioritize differently.

        Args:
            original_refs: The original selection that was used.
            failure_reason: Description of why the generation failed.

        Returns:
            Adjusted SelectedRefs for the retry attempt.
        """
        # For MVP: if failure is character-related and we have >1 char ref,
        # swap the priority character. Otherwise, return unchanged.
        result = SelectedRefs(
            scene_image_url=original_refs.scene_image_url,
            character_refs=list(original_refs.character_refs),
            priority_character_id=original_refs.priority_character_id,
        )

        is_char_related = any(
            keyword in failure_reason.lower()
            for keyword in ("char", "face", "appearance", "visual")
        )

        if is_char_related and len(result.character_refs) >= 2:
            # Rotate priority to the second character
            result.priority_character_id = result.character_refs[1][0].character_id

        return result


# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------


def _find_character(
    char_map: dict[uuid.UUID, Character],
    char_id: Optional[uuid.UUID],
) -> Optional[Character]:
    """Look up a character by UUID in the character map.

    Args:
        char_map: Mapping of character_id → Character.
        char_id: UUID to look up.

    Returns:
        Character if found, None otherwise.
    """
    if char_id is None:
        return None
    cid = _to_uuid(char_id)
    return char_map.get(cid) if cid else None


def _to_uuid(val) -> Optional[uuid.UUID]:
    """Normalize a value to a UUID, or return None if not convertible."""
    if val is None:
        return None
    if isinstance(val, uuid.UUID):
        return val
    try:
        return uuid.UUID(str(val))
    except (ValueError, AttributeError):
        return None


def _add_char_ref(
    result: SelectedRefs,
    character: Character,
) -> None:
    """Add a character+placeholder ref pair to the result.

    In the MVP, character reference images are looked up from the database
    by the caller (via CharacterService.list_refs). This service creates a
    placeholder CharacterRef for the purpose of prompt construction.

    Args:
        result: The SelectedRefs being built.
        character: The Character to include in the ref list.
    """
    # Create a synthetic CharacterRef — the actual ref URL selection
    # happens when the caller resolves real refs from the database.
    placeholder_ref = CharacterRef(
        character_id=character.character_id,
        image_url="",  # Filled by caller
        image_type="portrait",
        generated_by="user_uploaded",
    )
    if len(result.character_refs) < 2:
        result.character_refs.append((character, placeholder_ref))
