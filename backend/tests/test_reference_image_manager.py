"""Unit tests for the ReferenceImageManager service.

Covers reference image selection logic for different character counts
(0, 1, 2, 3+), speaker swap detection, and retry adjustment.
"""

import uuid

import pytest

from app.models.character import Character
from app.models.scene import Scene
from app.services.reference_image_manager import (
    MAX_REFS_PER_GENERATION,
    ReferenceImageManager,
    SelectedRefs,
)


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------


@pytest.fixture
def char_a() -> Character:
    """Primary character — protagonist."""
    return Character(
        character_id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        story_id=uuid.uuid4(),
        name="Alice",
        role="Protagonist",
    )


@pytest.fixture
def char_b() -> Character:
    """Secondary character — antagonist."""
    return Character(
        character_id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        story_id=uuid.uuid4(),
        name="Bob",
        role="Antagonist",
    )


@pytest.fixture
def char_c() -> Character:
    """Third character — supporting."""
    return Character(
        character_id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        story_id=uuid.uuid4(),
        name="Charlie",
        role="Supporting",
    )


@pytest.fixture
def char_d() -> Character:
    """Fourth character — background."""
    return Character(
        character_id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        story_id=uuid.uuid4(),
        name="Dana",
        role="Background",
    )


# ---------------------------------------------------------------------------
# Selection Tests
# ---------------------------------------------------------------------------


class TestSelectRefs:
    """Tests for select_refs() character-count logic."""

    def test_zero_characters_establishing_shot(
        self, char_a: Character, char_b: Character
    ):
        """0 characters → scene image only (no character refs)."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[],
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b],
        )

        assert len(result.character_refs) == 0
        assert result.scene_image_url is None
        assert result.total_ref_count <= 1  # scene image (None) + 0 chars

    def test_zero_characters_with_previous_scene(
        self, char_a: Character, char_b: Character
    ):
        """Establishing shot with previous scene image URL."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=1,
            characters_present=[],
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b],
            previous_scene_image_url="https://cdn.dramatix.com/prev_scene.png",
        )

        assert result.scene_image_url == "https://cdn.dramatix.com/prev_scene.png"
        assert len(result.character_refs) == 0

    def test_one_character_solo_monologue(
        self, char_a: Character, char_b: Character
    ):
        """1 character → scene image + single character ref."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[char_a.character_id],
            primary_speaker=char_a.character_id,
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b],
        )

        assert len(result.character_refs) == 1
        assert result.character_refs[0][0].character_id == char_a.character_id
        assert result.priority_character_id == char_a.character_id

    def test_two_characters_dialogue(
        self, char_a: Character, char_b: Character
    ):
        """2 characters → scene image + both character refs."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[char_a.character_id, char_b.character_id],
            primary_speaker=char_a.character_id,
            primary_listener=char_b.character_id,
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b],
        )

        assert len(result.character_refs) == 2
        ref_ids = {ref[0].character_id for ref in result.character_refs}
        assert char_a.character_id in ref_ids
        assert char_b.character_id in ref_ids

    def test_three_plus_characters_priorities(
        self,
        char_a: Character,
        char_b: Character,
        char_c: Character,
        char_d: Character,
    ):
        """3+ characters → scene + primary_speaker + primary_listener."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[
                char_a.character_id,
                char_b.character_id,
                char_c.character_id,
                char_d.character_id,
            ],
            primary_speaker=char_a.character_id,
            primary_listener=char_b.character_id,
        )

        all_chars = [char_a, char_b, char_c, char_d]

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=all_chars,
        )

        # Max 2 character refs (primary + listener)
        assert len(result.character_refs) <= 2
        # Priority character should be the primary speaker
        assert result.priority_character_id == char_a.character_id

    def test_three_characters_no_primary_specified(
        self, char_a: Character, char_b: Character, char_c: Character
    ):
        """3+ characters with no primary → fallback to first in result."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[
                char_a.character_id,
                char_b.character_id,
                char_c.character_id,
            ],
            # No primary_speaker or primary_listener specified
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b, char_c],
        )

        # With no primary specified, no specific characters prioritized
        # but the result structure should still be valid
        assert isinstance(result.character_refs, list)

    def test_character_not_found_in_cast(
        self, char_a: Character, char_b: Character
    ):
        """If a character in the scene isn't in the cast list, skip them."""
        unknown_id = uuid.uuid4()
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[char_a.character_id, unknown_id],
            primary_speaker=char_a.character_id,
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b],  # char_b in cast but not in scene
        )

        # Only char_a should be selected (unknown_id is skipped)
        assert len(result.character_refs) == 1
        assert result.character_refs[0][0].character_id == char_a.character_id

    def test_priority_character_set(
        self, char_a: Character, char_b: Character
    ):
        """Priority character should be set to primary speaker."""
        scene = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            characters_present=[char_a.character_id, char_b.character_id],
            primary_speaker=char_b.character_id,
            primary_listener=char_a.character_id,
        )

        result = ReferenceImageManager.select_refs(
            scene=scene,
            characters=[char_a, char_b],
        )

        # Primary speaker is Bob, priority should be Bob
        assert result.priority_character_id == char_b.character_id


# ---------------------------------------------------------------------------
# Speaker Swap Detection Tests
# ---------------------------------------------------------------------------


class TestSpeakerSwap:
    """Tests for detect_speaker_swap()."""

    def test_same_speaker_no_swap(
        self, char_a: Character, char_b: Character
    ):
        """Same primary speaker in two scenes → no swap."""
        prev = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            primary_speaker=char_a.character_id,
        )
        curr = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=1,
            primary_speaker=char_a.character_id,
        )

        assert not ReferenceImageManager.detect_speaker_swap(prev, curr)

    def test_different_speaker_swap(
        self, char_a: Character, char_b: Character
    ):
        """Different primary speaker → swap detected."""
        prev = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            primary_speaker=char_a.character_id,
        )
        curr = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=1,
            primary_speaker=char_b.character_id,
        )

        assert ReferenceImageManager.detect_speaker_swap(prev, curr)

    def test_null_speaker_swap(self, char_a: Character):
        """Null speaker in previous scene → swap detected."""
        prev = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=0,
            primary_speaker=None,
        )
        curr = Scene(
            scene_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            index=1,
            primary_speaker=char_a.character_id,
        )

        assert ReferenceImageManager.detect_speaker_swap(prev, curr)


# ---------------------------------------------------------------------------
# Retry Adjustment Tests
# ---------------------------------------------------------------------------


class TestRetryAdjustment:
    """Tests for select_refs_for_retry()."""

    @pytest.fixture
    def two_char_refs(self) -> SelectedRefs:
        """SelectedRefs with two characters."""
        char_a = Character(
            character_id=uuid.uuid4(),
            user_id=uuid.uuid4(),
            name="Alice",
        )
        char_b = Character(
            character_id=uuid.uuid4(),
            user_id=uuid.uuid4(),
            name="Bob",
        )
        return SelectedRefs(
            scene_image_url="https://cdn.dramatix.com/scene.png",
            character_refs=[(char_a, None), (char_b, None)],
            priority_character_id=char_a.character_id,
        )

    def test_char_related_failure_rotates_priority(
        self, two_char_refs: SelectedRefs
    ):
        """Character-related failure should swap priority character."""
        result = ReferenceImageManager.select_refs_for_retry(
            original_refs=two_char_refs,
            failure_reason="Character faces are blurry and unrecognizable",
        )

        # Priority should now be the second character
        assert (
            result.priority_character_id
            == two_char_refs.character_refs[1][0].character_id
        )

    def test_non_char_failure_keeps_priority(
        self, two_char_refs: SelectedRefs
    ):
        """Non-character failure should keep original priority."""
        result = ReferenceImageManager.select_refs_for_retry(
            original_refs=two_char_refs,
            failure_reason="Server timeout, try again",
        )

        # Priority unchanged
        assert (
            result.priority_character_id
            == two_char_refs.character_refs[0][0].character_id
        )

    def test_single_char_ref_no_rotation(self):
        """With only one character ref, priority can't rotate."""
        char_a = Character(
            character_id=uuid.uuid4(),
            user_id=uuid.uuid4(),
            name="Alice",
        )
        single_ref = SelectedRefs(
            scene_image_url="https://cdn.dramatix.com/scene.png",
            character_refs=[(char_a, None)],
            priority_character_id=char_a.character_id,
        )

        result = ReferenceImageManager.select_refs_for_retry(
            original_refs=single_ref,
            failure_reason="Character face is deformed",
        )

        # With only 1 char, priority stays the same (can't rotate)
        assert result.priority_character_id == char_a.character_id


# ---------------------------------------------------------------------------
# Constants Tests
# ---------------------------------------------------------------------------


class TestConstants:
    """Verify constants are correct."""

    def test_max_refs_per_generation(self):
        """Should be 3: scene image + up to 2 character refs."""
        assert MAX_REFS_PER_GENERATION == 3
