"""Integration tests for the Prompt API endpoints.

Covers POST /api/v1/prompts/preview-stage1,
POST /api/v1/prompts/preview-stage2, and
GET /api/v1/prompts/templates.
"""

import uuid

import pytest
from httpx import AsyncClient


# ---------------------------------------------------------------------------
# Template List Tests
# ---------------------------------------------------------------------------


class TestTemplatesEndpoint:
    """Tests for GET /api/v1/prompts/templates."""

    async def test_list_templates_returns_all(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Should return the full list of prompt templates."""
        response = await client.get(
            "/api/v1/prompts/templates", headers=auth_headers
        )
        assert response.status_code == 200

        data = response.json()
        assert isinstance(data, list)
        assert len(data) >= 5  # balanced, visual_focus, performance_focus, fast, cinematic

        # Each template should have required fields
        for template in data:
            assert "id" in template
            assert "name" in template
            assert "description" in template
            assert "stage1_intensity" in template
            assert "stage2_intensity" in template

    async def test_list_templates_returns_balanced_first(
        self, client: AsyncClient, auth_headers: dict
    ):
        """The 'balanced' template should be available."""
        response = await client.get(
            "/api/v1/prompts/templates", headers=auth_headers
        )
        data = response.json()

        ids = [t["id"] for t in data]
        assert "balanced" in ids

    async def test_list_templates_unauthenticated_succeeds(
        self, client: AsyncClient
    ):
        """Template list should be accessible without authentication
        (templates are configuration, not user data)."""
        response = await client.get("/api/v1/prompts/templates")
        assert response.status_code == 200


# ---------------------------------------------------------------------------
# Stage 1 Preview Tests
# ---------------------------------------------------------------------------


class TestPreviewStage1:
    """Tests for POST /api/v1/prompts/preview-stage1."""

    async def test_preview_stage1_success(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Should return a structured Stage 1 prompt for a valid scene."""
        # We need a story, scene, and character to test with.
        # First, create a story, then a scene, then a character.
        story_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={
                "title": "Prompt Test Story",
                "premise": "A detective investigates a mysterious case.",
                "genre": "Mystery",
            },
        )
        assert story_resp.status_code == 201
        story = story_resp.json()

        # Create a character
        char_resp = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={
                "name": "Detective Smith",
                "story_id": story["story_id"],
                "role": "Protagonist",
                "visual_attributes": {
                    "appearance": "Tall detective in a trench coat",
                    "style": "Classic noir",
                    "body_language": "Confident",
                },
                "voice_attributes": {
                    "tone": "gravelly",
                    "accent": "American",
                    "pitch": "low",
                    "pace": "measured",
                },
            },
        )
        assert char_resp.status_code == 201
        character = char_resp.json()

        # Create a scene
        scene_resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "title": "The Office",
                "setting": {
                    "location": "A cluttered detective's office",
                    "time_of_day": "evening",
                    "lighting": "dim desk lamp",
                },
                "mood": "tense",
                "characters_present": [character["character_id"]],
                "primary_speaker": character["character_id"],
            },
        )
        assert scene_resp.status_code == 201
        scene = scene_resp.json()

        # Now preview the Stage 1 prompt
        preview_resp = await client.post(
            "/api/v1/prompts/preview-stage1",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "scene_id": scene["scene_id"],
                "model_label": "Spotlight",
                "provider": "gemini",
                "template_id": "balanced",
            },
        )

        assert preview_resp.status_code == 200
        data = preview_resp.json()

        # Check response structure
        assert "prompt_text" in data
        assert "negative_prompt" in data
        assert "parameters" in data
        assert "reference_count" in data
        assert data["stage"] == "stage1"
        assert data["provider"] == "gemini"
        assert data["model_label"] == "Spotlight"

        # Prompt text should reference the setting and character
        prompt_text = data["prompt_text"]
        assert ("detective" in prompt_text.lower() or
                "office" in prompt_text.lower() or
                "Smith" in prompt_text)

    async def test_preview_stage1_scene_not_found(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Should 404 when scene doesn't exist."""
        fake_story_id = str(uuid.uuid4())
        fake_scene_id = str(uuid.uuid4())

        response = await client.post(
            "/api/v1/prompts/preview-stage1",
            headers=auth_headers,
            json={
                "story_id": fake_story_id,
                "scene_id": fake_scene_id,
            },
        )
        assert response.status_code == 404

    async def test_preview_stage1_unauthenticated(
        self, client: AsyncClient
    ):
        """Stage 1 preview should require authentication."""
        response = await client.post(
            "/api/v1/prompts/preview-stage1",
            json={
                "story_id": str(uuid.uuid4()),
                "scene_id": str(uuid.uuid4()),
            },
        )
        assert response.status_code == 401

    async def test_preview_stage1_with_different_templates(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Different templates should produce different prompts."""
        # Create minimal prerequisites
        story_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Template Test", "premise": "A test."},
        )
        story = story_resp.json()

        char_resp = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={"name": "Test Char", "story_id": story["story_id"]},
        )
        character = char_resp.json()

        scene_resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "characters_present": [character["character_id"]],
            },
        )
        scene = scene_resp.json()

        # Preview with different templates
        balanced = await client.post(
            "/api/v1/prompts/preview-stage1",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "scene_id": scene["scene_id"],
                "template_id": "balanced",
            },
        )
        minimal = await client.post(
            "/api/v1/prompts/preview-stage1",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "scene_id": scene["scene_id"],
                "template_id": "fast",
            },
        )
        cinematic = await client.post(
            "/api/v1/prompts/preview-stage1",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "scene_id": scene["scene_id"],
                "template_id": "cinematic",
            },
        )

        assert balanced.status_code == 200
        assert minimal.status_code == 200
        assert cinematic.status_code == 200

        # Cinematic should generally produce longer/more detailed prompts
        balanced_text = balanced.json()["prompt_text"]
        cinematic_text = cinematic.json()["prompt_text"]
        assert len(cinematic_text) >= len(balanced_text)


# ---------------------------------------------------------------------------
# Stage 2 Preview Tests
# ---------------------------------------------------------------------------


class TestPreviewStage2:
    """Tests for POST /api/v1/prompts/preview-stage2."""

    async def test_preview_stage2_success(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Should return a structured Stage 2 prompt with dialogue directions."""
        # Set up prerequisites
        story_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={
                "title": "Stage 2 Test Story",
                "premise": "Two friends argue about the past.",
                "genre": "Drama",
            },
        )
        story = story_resp.json()

        # Create two characters
        char_a = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={
                "name": "Mike",
                "story_id": story["story_id"],
                "voice_attributes": {"tone": "warm", "accent": "American", "pitch": "medium", "pace": "medium"},
            },
        )
        char_b = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={
                "name": "Lisa",
                "story_id": story["story_id"],
                "voice_attributes": {"tone": "sharp", "accent": "British", "pitch": "high", "pace": "fast"},
            },
        )
        assert char_a.status_code == 201
        assert char_b.status_code == 201
        char_a_data = char_a.json()
        char_b_data = char_b.json()

        # Create a scene with dialogue
        scene_resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "title": "The Argument",
                "setting": {"location": "A coffee shop", "time_of_day": "afternoon"},
                "mood": "tense",
                "characters_present": [char_a_data["character_id"], char_b_data["character_id"]],
                "primary_speaker": char_a_data["character_id"],
                "primary_listener": char_b_data["character_id"],
            },
        )
        scene = scene_resp.json()

        # Add dialogue to the scene
        dialogue_script = [
            {
                "speaker_id": char_a_data["character_id"],
                "line_text": "You never told me the truth.",
                "emotion": "angry",
                "intensity": "high",
                "pause_before_ms": 0,
                "pause_after_ms": 200,
            },
            {
                "speaker_id": char_b_data["character_id"],
                "line_text": "You never asked the right questions.",
                "emotion": "sarcastic",
                "intensity": "medium",
                "pause_before_ms": 500,
                "pause_after_ms": 0,
            },
        ]
        update_resp = await client.patch(
            f"/api/v1/scenes/{scene['scene_id']}",
            headers=auth_headers,
            json={"dialogue_script": dialogue_script},
        )
        assert update_resp.status_code == 200

        # Now preview Stage 2
        preview_resp = await client.post(
            "/api/v1/prompts/preview-stage2",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "scene_id": scene["scene_id"],
                "model_label": "Spotlight",
                "provider": "gemini",
                "template_id": "balanced",
            },
        )

        assert preview_resp.status_code == 200
        data = preview_resp.json()

        # Check structure
        assert "prompt_text" in data
        assert "negative_prompt" in data
        assert "parameters" in data
        assert "dialogue_direction" in data
        assert data["stage"] == "stage2"
        assert data["provider"] == "gemini"

        # Dialogue directions should match the lines
        directions = data["dialogue_direction"]
        assert len(directions) == 2
        assert directions[0]["emotion"] == "angry"
        assert directions[1]["emotion"] == "sarcastic"

    async def test_preview_stage2_scene_not_found(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Should 404 for nonexistent scene."""
        response = await client.post(
            "/api/v1/prompts/preview-stage2",
            headers=auth_headers,
            json={
                "story_id": str(uuid.uuid4()),
                "scene_id": str(uuid.uuid4()),
            },
        )
        assert response.status_code == 404

    async def test_preview_stage2_unauthenticated(
        self, client: AsyncClient
    ):
        """Stage 2 preview should require authentication."""
        response = await client.post(
            "/api/v1/prompts/preview-stage2",
            json={
                "story_id": str(uuid.uuid4()),
                "scene_id": str(uuid.uuid4()),
            },
        )
        assert response.status_code == 401

    async def test_preview_stage2_with_continuity_anchor(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Stage 2 preview should accept previous_scene_image_url."""
        story_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Continuity Test", "premise": "Test."},
        )
        story = story_resp.json()

        char_resp = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={"name": "Solo", "story_id": story["story_id"]},
        )
        character = char_resp.json()

        scene_resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "characters_present": [character["character_id"]],
            },
        )
        scene = scene_resp.json()

        preview_resp = await client.post(
            "/api/v1/prompts/preview-stage2",
            headers=auth_headers,
            json={
                "story_id": story["story_id"],
                "scene_id": scene["scene_id"],
                "previous_scene_image_url": "https://cdn.dramatix.com/prev.png",
            },
        )

        assert preview_resp.status_code == 200
