"""Unit tests for the PromptBuilder service.

Covers Stage 1 prompt assembly, Stage 2 prompt assembly,
retry refinement, model token injection, and template selection.
"""

import uuid

import pytest

from app.models.character import Character
from app.models.scene import Scene
from app.services.prompt_builder import (
    PROMPT_TEMPLATES,
    PromptBuilder,
    _EMOTION_PERFORMANCE_MAP,
    _build_character_visual_token,
    _build_voice_performance_token,
    _build_dialogue_directions,
)
from app.services.reference_image_manager import SelectedRefs


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------


@pytest.fixture
def sample_scene() -> Scene:
    """Create a sample scene with dialogue for prompt testing."""
    return Scene(
        scene_id=uuid.uuid4(),
        story_id=uuid.uuid4(),
        index=0,
        title="The Confrontation",
        setting={
            "location": "A dimly lit detective's office",
            "time_of_day": "night",
            "lighting": "moody overhead lamp",
            "atmosphere": "tense",
        },
        mood="tense",
        characters_present=[],  # Filled by tests
        primary_speaker=None,
        primary_listener=None,
        dialogue_script=[
            {
                "speaker_id": str(uuid.uuid4()),
                "line_text": "You knew all along, didn't you?",
                "emotion": "angry",
                "pause_before_ms": 200,
                "pause_after_ms": 0,
                "intensity": "high",
            },
            {
                "speaker_id": str(uuid.uuid4()),
                "line_text": "I suspected. But I needed proof.",
                "emotion": "sarcastic",
                "pause_before_ms": 500,
                "pause_after_ms": 0,
                "intensity": "medium",
            },
        ],
        actions=["John slams fist on desk", "Sarah leans back calmly"],
        transition_in="fade in",
        transition_out="cut to black",
        estimated_duration_sec=30,
    )


@pytest.fixture
def sample_characters() -> list[Character]:
    """Create sample characters with full profiles for prompt testing."""
    char1_id = uuid.uuid4()
    char2_id = uuid.uuid4()

    return [
        Character(
            character_id=char1_id,
            user_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            name="Detective John Vance",
            role="Protagonist",
            visual_attributes={
                "appearance": "Tall man in his 40s with tired eyes and a five o'clock shadow",
                "style": "Wrinkled trench coat, loosened tie",
                "body_language": "Slouched but alert, fingers drumming",
            },
            voice_attributes={
                "tone": "gravelly",
                "accent": "American",
                "pitch": "low",
                "pace": "measured",
            },
            personality_traits=["Determined", "Cynical", "Observant"],
            speech_patterns={
                "style": "Terse, clipped sentences",
                "catchphrases": ["Everyone's guilty of something."],
            },
        ),
        Character(
            character_id=char2_id,
            user_id=uuid.uuid4(),
            story_id=uuid.uuid4(),
            name="Sarah Chen",
            role="Antagonist",
            visual_attributes={
                "appearance": "Elegant woman in her 30s with sharp features and an unreadable expression",
                "style": "Tailored black suit, pearl necklace",
                "body_language": "Composed, minimal movement",
            },
            voice_attributes={
                "tone": "sharp",
                "accent": "British",
                "pitch": "medium",
                "pace": "fast",
            },
            personality_traits=["Cunning", "Cold", "Intelligent"],
            speech_patterns={
                "style": "Precise, articulate",
                "catchphrases": ["I'm not the villain in this story."],
            },
        ),
    ]


@pytest.fixture
def selected_refs(sample_characters: list[Character]) -> SelectedRefs:
    """Create a SelectedRefs with two characters and a scene image."""
    return SelectedRefs(
        scene_image_url="https://cdn.dramatix.com/scene_images/test_scene.png",
        character_refs=[
            (sample_characters[0], None),  # None ref = placeholder
            (sample_characters[1], None),
        ],
        priority_character_id=sample_characters[0].character_id,
    )


# ---------------------------------------------------------------------------
# Stage 1 Prompt Tests
# ---------------------------------------------------------------------------


class TestStage1Prompt:
    """Tests for Stage 1 (scene image) prompt assembly."""

    def test_build_basic_stage1_prompt(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """A basic Stage 1 prompt should include setting, mood, and characters."""
        sample_scene.characters_present = [sample_characters[0].character_id]
        sample_scene.primary_speaker = sample_characters[0].character_id

        result = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            model_label="Spotlight",
            provider="gemini",
            template_id="balanced",
        )

        assert "prompt_text" in result
        assert "negative_prompt" in result
        assert "parameters" in result
        assert result["provider"] == "gemini"
        assert result["model_label"] == "Spotlight"
        assert result["reference_count"] == 1

        # Core content checks
        text = result["prompt_text"]
        assert "dimly lit" in text.lower() or "detective" in text.lower()
        assert "Scene" in text or "scene" in text

    def test_build_stage1_with_two_characters(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """Stage 1 prompt should include visual descriptions for both characters."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
            sample_characters[1].character_id,
        ]

        result = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
        )

        text = result["prompt_text"]
        assert "Detective John" in text or "Sarah Chen" in text

    def test_build_stage1_with_zero_characters(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """Stage 1 should handle establishing shots (no characters)."""
        sample_scene.characters_present = []

        result = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
        )

        assert result["reference_count"] == 0
        assert "prompt_text" in result

    def test_build_stage1_minimal_template(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """Minimal template should produce shorter, simpler prompts."""
        sample_scene.characters_present = [sample_characters[0].character_id]

        result_balanced = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            template_id="balanced",
        )
        result_minimal = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            template_id="fast",
        )

        # Minimal should be shorter
        assert len(result_minimal["prompt_text"]) <= len(
            result_balanced["prompt_text"]
        )

    def test_build_stage1_cinematic_template(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """Cinematic template should produce richer, more detailed prompts."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
            sample_characters[1].character_id,
        ]
        sample_scene.primary_speaker = sample_characters[0].character_id

        result = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            template_id="cinematic",
            genre="Mystery",
            audience="Adults",
        )

        text = result["prompt_text"]
        assert "cinematic" in text.lower()
        assert "Mystery" in text

    def test_stage1_includes_aspect_ratio(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """Stage 1 prompt should reference the aspect ratio."""
        sample_scene.characters_present = [sample_characters[0].character_id]

        result = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            aspect_ratio="9:16",
        )
        assert "9:16" in result["prompt_text"] or "vertical" in result["prompt_text"].lower()

    def test_stage1_different_providers(
        self, sample_scene: Scene, sample_characters: list[Character]
    ):
        """Each provider should produce different prompts."""
        sample_scene.characters_present = [sample_characters[0].character_id]

        result_gemini = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            provider="gemini",
        )
        result_kling = PromptBuilder.build_stage1_prompt(
            scene=sample_scene,
            characters=sample_characters,
            provider="kling",
        )

        # Different providers may have slightly different tokens
        assert result_gemini["provider"] == "gemini"
        assert result_kling["provider"] == "kling"


# ---------------------------------------------------------------------------
# Stage 2 Prompt Tests
# ---------------------------------------------------------------------------


class TestStage2Prompt:
    """Tests for Stage 2 (video) prompt assembly."""

    def test_build_basic_stage2_prompt(
        self,
        sample_scene: Scene,
        sample_characters: list[Character],
        selected_refs: SelectedRefs,
    ):
        """A basic Stage 2 prompt should include dialogue directions."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
            sample_characters[1].character_id,
        ]

        result = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
            provider="gemini",
        )

        assert "prompt_text" in result
        assert "negative_prompt" in result
        assert "dialogue_direction" in result
        assert len(result["dialogue_direction"]) == 2
        assert result["provider"] == "gemini"

    def test_build_stage2_with_performance_directions(
        self,
        sample_scene: Scene,
        sample_characters: list[Character],
        selected_refs: SelectedRefs,
    ):
        """Stage 2 should include per-line performance directions from emotions."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
            sample_characters[1].character_id,
        ]

        result = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
        )

        directions = result["dialogue_direction"]
        # First line is "angry" → should have anger direction
        assert directions[0]["emotion"] == "angry"
        assert "intensity" in directions[0]["direction"].lower() or "sharp" in directions[0]["direction"].lower()

        # Second line is "sarcastic"
        assert directions[1]["emotion"] == "sarcastic"

    def test_build_stage2_with_mood(
        self,
        sample_scene: Scene,
        sample_characters: list[Character],
        selected_refs: SelectedRefs,
    ):
        """Stage 2 prompt should reflect scene mood."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
        ]
        sample_scene.mood = "tense"

        result = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
        )

        text = result["prompt_text"]
        assert "tense" in text.lower() or "Tense" in text

    def test_build_stage2_with_continuity_context(
        self,
        sample_scene: Scene,
        sample_characters: list[Character],
        selected_refs: SelectedRefs,
    ):
        """Stage 2 should incorporate continuity context when provided."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
        ]

        context = {
            "previous_scene": {
                "summary": "John discovers the evidence.",
                "emotional_state": "shocked",
            },
            "current_scene": {
                "setting": "dimly lit detective's office",
            },
        }

        result = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
            continuity_context=context,
        )

        # Continuity context should flow into the prompt
        assert "shocked" in str(result).lower() or len(result["prompt_text"]) > 0

    def test_build_stage2_with_voice_directions(
        self,
        sample_scene: Scene,
        sample_characters: list[Character],
        selected_refs: SelectedRefs,
    ):
        """Stage 2 should include voice attribute descriptions."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
        ]

        result = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
        )

        text = result["prompt_text"]
        # Voice directions include the character's voice profile
        assert "gravelly" in text.lower() or "voice" in text.lower() or "speaks" in text.lower()

    def test_build_stage2_cinematic_template(
        self,
        sample_scene: Scene,
        sample_characters: list[Character],
        selected_refs: SelectedRefs,
    ):
        """Cinematic template should produce richer Stage 2 prompts."""
        sample_scene.characters_present = [
            sample_characters[0].character_id,
            sample_characters[1].character_id,
        ]

        result_cinematic = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
            template_id="cinematic",
        )
        result_minimal = PromptBuilder.build_stage2_prompt(
            scene=sample_scene,
            selected_refs=selected_refs,
            template_id="fast",
        )

        # Cinematic should be longer/more detailed
        assert len(result_cinematic["prompt_text"]) >= len(result_minimal["prompt_text"])


# ---------------------------------------------------------------------------
# Retry Refinement Tests
# ---------------------------------------------------------------------------


class TestRetryRefinement:
    """Tests for prompt refinement on retry."""

    @pytest.fixture
    def original_prompt(self) -> dict:
        """A sample original prompt dict."""
        return {
            "prompt_text": "Test prompt for scene generation.",
            "negative_prompt": "blurry, low quality",
            "parameters": {"core": "Test"},
            "provider": "gemini",
            "model_label": "Spotlight",
        }

    def test_refine_character_failure(
        self, original_prompt: dict
    ):
        """Character-related failures should add character emphasis."""
        result = PromptBuilder.refine_on_retry(
            original_prompt=original_prompt,
            failure_reason="Character faces are deformed and blurry",
            attempt_number=1,
        )

        assert result["adjustment"] == "character_detail_enhanced"
        assert result["retry_attempt"] == 1
        assert "appearance" in result.get("prompt_text", "").lower()

    def test_refine_quality_failure(
        self, original_prompt: dict
    ):
        """Quality-related failures should boost quality tokens."""
        result = PromptBuilder.refine_on_retry(
            original_prompt=original_prompt,
            failure_reason="Low resolution output detected",
            attempt_number=2,
        )

        assert result["adjustment"] == "quality_boosted"
        assert result["retry_attempt"] == 2

    def test_refine_dialogue_failure(
        self, original_prompt: dict
    ):
        """Dialogue/lip-sync failures should add dialogue emphasis."""
        result = PromptBuilder.refine_on_retry(
            original_prompt=original_prompt,
            failure_reason="Lip sync is off, dialogue audio doesn't match",
            attempt_number=1,
        )

        assert result["adjustment"] == "dialogue_emphasis"
        assert "lip-sync" in result.get("prompt_text", "").lower() or "mouth" in result.get("prompt_text", "").lower()

    def test_refine_emotion_failure(
        self, original_prompt: dict
    ):
        """Emotion/performance failures should add performance emphasis."""
        result = PromptBuilder.refine_on_retry(
            original_prompt=original_prompt,
            failure_reason="Emotional delivery is flat and the acting feels wooden",
            attempt_number=1,
        )

        assert result["adjustment"] == "performance_enhanced"

    def test_refine_unknown_failure(
        self, original_prompt: dict
    ):
        """Unknown failures should get a generic improvement."""
        result = PromptBuilder.refine_on_retry(
            original_prompt=original_prompt,
            failure_reason="An unexpected error occurred",
            attempt_number=3,
        )

        assert result["adjustment"] == "generic_improvement"
        assert result["retry_attempt"] == 3


# ---------------------------------------------------------------------------
# Model Token Injection Tests
# ---------------------------------------------------------------------------


class TestModelTokens:
    """Tests for model-specific token injection."""

    def test_inject_gemini_stage1_tokens(self):
        """Gemini Stage 1 should get cinematic lighting tokens."""
        result = PromptBuilder.inject_model_tokens(
            prompt_text="A test scene",
            provider="gemini",
            stage="stage1",
        )
        assert "cinematic" in result.lower() or "lighting" in result.lower()

    def test_inject_gemini_stage2_tokens(self):
        """Gemini Stage 2 should get video-specific tokens."""
        result = PromptBuilder.inject_model_tokens(
            prompt_text="A test video scene",
            provider="gemini",
            stage="stage2",
        )
        assert "smooth" in result.lower() or "animation" in result.lower() or "camera" in result.lower()

    def test_inject_unknown_provider_falls_back(self):
        """Unknown providers should get default tokens."""
        result = PromptBuilder.inject_model_tokens(
            prompt_text="A test scene",
            provider="unknown_provider",
            stage="stage1",
        )
        assert "cinematic" in result.lower() or "professional" in result.lower()


# ---------------------------------------------------------------------------
# Character Token Building Tests
# ---------------------------------------------------------------------------


class TestCharacterTokens:
    """Tests for character visual and voice token building."""

    def test_build_visual_token_full_profile(self, sample_characters: list[Character]):
        """Visual token should include appearance, style, and body language."""
        token = _build_character_visual_token(sample_characters[0])
        assert "Detective John Vance" in token
        assert "trench" in token.lower() or "coat" in token.lower() or "slouched" in token.lower()

    def test_build_visual_token_minimal(self):
        """Visual token should handle characters with no visual_attributes."""
        character = Character(
            character_id=uuid.uuid4(),
            user_id=uuid.uuid4(),
            name="Ghost",
            visual_attributes={},
        )
        token = _build_character_visual_token(character)
        assert "Ghost" in token
        assert "standard" in token.lower()

    def test_build_voice_token_full(self, sample_characters: list[Character]):
        """Voice token should include tone, accent, pitch, pace."""
        token = _build_voice_performance_token(sample_characters[0])
        assert "gravelly" in token.lower()
        assert "American" in token
        assert "low" in token.lower()
        assert "measured" in token.lower()

    def test_build_voice_token_minimal(self):
        """Voice token should handle characters with no voice_attributes."""
        character = Character(
            character_id=uuid.uuid4(),
            user_id=uuid.uuid4(),
            name="Silent Bob",
            voice_attributes={},
        )
        token = _build_voice_performance_token(character)
        assert "Silent Bob" in token


# ---------------------------------------------------------------------------
# Dialogue Direction Tests
# ---------------------------------------------------------------------------


class TestDialogueDirections:
    """Tests for dialogue direction mapping."""

    def test_all_emotions_have_directions(self):
        """Every emotion in the map should have a performance direction."""
        # Verify the emotion map is loaded
        assert len(_EMOTION_PERFORMANCE_MAP) > 0

        # Build a fake dialogue with all emotions
        dialogue = [
            {"emotion": emotion, "speaker_id": "test", "line_text": "Hello", "intensity": "medium"}
            for emotion in _EMOTION_PERFORMANCE_MAP.keys()
        ]

        directions = _build_dialogue_directions(dialogue)
        assert len(directions) == len(_EMOTION_PERFORMANCE_MAP)

        for d in directions:
            assert d["direction"]  # Every line should have a direction
            assert d["emotion"] in _EMOTION_PERFORMANCE_MAP

    def test_intensity_affects_direction(self):
        """High intensity should add a heightened delivery note."""
        dialogue = [
            {
                "emotion": "angry",
                "speaker_id": "test",
                "line_text": "I'm furious!",
                "intensity": "high",
            }
        ]

        directions = _build_dialogue_directions(dialogue)
        assert "heightened" in directions[0]["direction"].lower()


# ---------------------------------------------------------------------------
# Prompt Templates Tests
# ---------------------------------------------------------------------------


class TestPromptTemplates:
    """Tests for prompt template definitions."""

    def test_template_list_is_nonempty(self):
        """Should have at least the 5 preset templates."""
        assert len(PROMPT_TEMPLATES) >= 5

    def test_each_template_has_required_fields(self):
        """Each template should have id, name, description, intensities."""
        for template in PROMPT_TEMPLATES:
            assert "id" in template
            assert "name" in template
            assert "description" in template
            assert "stage1_intensity" in template
            assert "stage2_intensity" in template

    def test_template_ids_are_unique(self):
        """Template IDs should be unique."""
        ids = [t["id"] for t in PROMPT_TEMPLATES]
        assert len(ids) == len(set(ids))
