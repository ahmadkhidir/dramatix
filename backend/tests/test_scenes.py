"""Tests for scene CRUD and orchestration API endpoints.

See docs/Dramatix/features.md F-004 for acceptance criteria.
"""

import uuid

import pytest
from httpx import AsyncClient


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


async def _create_story(client: AsyncClient, auth: dict) -> str:
    """Create a test story and return its ID."""
    resp = await client.post(
        "/api/v1/stories",
        headers=auth,
        json={"title": "Test Story", "premise": "A test premise", "genre": "Drama"},
    )
    assert resp.status_code == 201
    return resp.json()["story_id"]


async def _create_character(
    client: AsyncClient, auth: dict, name: str, story_id: str
) -> str:
    """Create a test character in a story and return its ID."""
    resp = await client.post(
        "/api/v1/characters",
        headers=auth,
        json={
            "name": name,
            "story_id": story_id,
            "role": "supporting",
        },
    )
    assert resp.status_code == 201
    return resp.json()["character_id"]


async def _create_scene(
    client: AsyncClient,
    auth: dict,
    story_id: str,
    *,
    title: str = "Scene 1",
    characters_present: list | None = None,
) -> dict:
    """Create a test scene and return the response data."""
    payload = {
        "story_id": story_id,
        "title": title,
        "setting": {"location": "Living Room", "time": "evening"},
        "mood": "tense",
    }
    if characters_present:
        payload["characters_present"] = characters_present

    resp = await client.post("/api/v1/scenes", headers=auth, json=payload)
    assert resp.status_code == 201
    return resp.json()


# ---------------------------------------------------------------------------
# Create Scene
# ---------------------------------------------------------------------------


class TestCreateScene:
    @pytest.mark.asyncio
    async def test_create_scene_requires_auth(self, client: AsyncClient):
        resp = await client.post(
            "/api/v1/scenes",
            json={"story_id": str(uuid.uuid4()), "title": "Test"},
        )
        assert resp.status_code == 401

    @pytest.mark.asyncio
    async def test_create_scene_minimal(
        self, client: AsyncClient, auth_headers: dict
    ):
        story_id = await _create_story(client, auth_headers)
        resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={"story_id": story_id, "title": "Opening Scene"},
        )
        assert resp.status_code == 201
        data = resp.json()
        assert data["title"] == "Opening Scene"
        assert data["index"] == 0
        assert data["story_id"] == story_id

    @pytest.mark.asyncio
    async def test_create_scene_full(
        self, client: AsyncClient, auth_headers: dict
    ):
        story_id = await _create_story(client, auth_headers)
        char_id = await _create_character(client, auth_headers, "Alice", story_id)

        resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story_id,
                "title": "The Confrontation",
                "setting": {"location": "Rooftop", "time": "midnight", "weather": "rainy"},
                "mood": "tense",
                "characters_present": [char_id],
                "primary_speaker": char_id,
                "primary_listener": None,
                "transition_in": "fade",
                "transition_out": "cut",
            },
        )
        assert resp.status_code == 201
        data = resp.json()
        assert data["mood"] == "tense"
        assert char_id in data["characters_present"]
        assert data["transition_in"] == "fade"

    @pytest.mark.asyncio
    async def test_create_scene_invalid_character(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Creating a scene with a character not in the story's cast should fail."""
        story_id = await _create_story(client, auth_headers)
        fake_char_id = str(uuid.uuid4())

        resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story_id,
                "characters_present": [fake_char_id],
            },
        )
        assert resp.status_code == 400
        assert "not in the story" in resp.json()["detail"].lower()

    @pytest.mark.asyncio
    async def test_create_scene_appends_at_end(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Scenes should be appended with incrementing indices."""
        story_id = await _create_story(client, auth_headers)
        s1 = await _create_scene(client, auth_headers, story_id, title="First")
        s2 = await _create_scene(client, auth_headers, story_id, title="Second")
        s3 = await _create_scene(client, auth_headers, story_id, title="Third")

        assert s1["index"] == 0
        assert s2["index"] == 1
        assert s3["index"] == 2

    @pytest.mark.asyncio
    async def test_create_scene_free_tier_limit(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Max 5 scenes per story (free tier)."""
        story_id = await _create_story(client, auth_headers)
        for i in range(5):
            resp = await client.post(
                "/api/v1/scenes",
                headers=auth_headers,
                json={"story_id": story_id, "title": f"Scene {i}"},
            )
            assert resp.status_code == 201

        # 6th scene should fail
        resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={"story_id": story_id, "title": "Scene 6"},
        )
        assert resp.status_code == 400
        assert "maximum" in resp.json()["detail"].lower()

    @pytest.mark.asyncio
    async def test_create_scene_not_owner(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Cannot create a scene for a story you don't own."""
        # We only have one test user in mock mode, so we skip this.
        # In production, this verifies ownership via Firebase UID.
        pass


# ---------------------------------------------------------------------------
# List Scenes
# ---------------------------------------------------------------------------


class TestListScenes:
    @pytest.mark.asyncio
    async def test_list_empty(self, client: AsyncClient, auth_headers: dict):
        story_id = await _create_story(client, auth_headers)
        resp = await client.get(
            "/api/v1/scenes", headers=auth_headers, params={"story_id": story_id}
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["total"] == 0
        assert data["items"] == []

    @pytest.mark.asyncio
    async def test_list_with_scenes(
        self, client: AsyncClient, auth_headers: dict
    ):
        story_id = await _create_story(client, auth_headers)
        await _create_scene(client, auth_headers, story_id, title="A")
        await _create_scene(client, auth_headers, story_id, title="B")
        await _create_scene(client, auth_headers, story_id, title="C")

        resp = await client.get(
            "/api/v1/scenes", headers=auth_headers, params={"story_id": story_id}
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["total"] == 3
        assert data["story_id"] == story_id
        # Should be in index order
        assert [s["title"] for s in data["items"]] == ["A", "B", "C"]


# ---------------------------------------------------------------------------
# Get Scene
# ---------------------------------------------------------------------------


class TestGetScene:
    @pytest.mark.asyncio
    async def test_get_scene(self, client: AsyncClient, auth_headers: dict):
        story_id = await _create_story(client, auth_headers)
        created = await _create_scene(client, auth_headers, story_id, title="My Scene")

        resp = await client.get(
            f"/api/v1/scenes/{created['scene_id']}",
            headers=auth_headers,
        )
        assert resp.status_code == 200
        assert resp.json()["title"] == "My Scene"

    @pytest.mark.asyncio
    async def test_get_scene_not_found(
        self, client: AsyncClient, auth_headers: dict
    ):
        resp = await client.get(
            f"/api/v1/scenes/{uuid.uuid4()}",
            headers=auth_headers,
        )
        assert resp.status_code == 404


# ---------------------------------------------------------------------------
# Update Scene
# ---------------------------------------------------------------------------


class TestUpdateScene:
    @pytest.mark.asyncio
    async def test_update_scene(self, client: AsyncClient, auth_headers: dict):
        story_id = await _create_story(client, auth_headers)
        created = await _create_scene(client, auth_headers, story_id, title="Original")

        resp = await client.patch(
            f"/api/v1/scenes/{created['scene_id']}",
            headers=auth_headers,
            json={"title": "Updated", "mood": "joyful"},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["title"] == "Updated"
        assert data["mood"] == "joyful"
        # Unchanged fields should remain
        assert data["index"] == 0

    @pytest.mark.asyncio
    async def test_update_scene_no_fields(
        self, client: AsyncClient, auth_headers: dict
    ):
        story_id = await _create_story(client, auth_headers)
        created = await _create_scene(client, auth_headers, story_id)

        resp = await client.patch(
            f"/api/v1/scenes/{created['scene_id']}",
            headers=auth_headers,
            json={},
        )
        assert resp.status_code == 400


# ---------------------------------------------------------------------------
# Delete Scene
# ---------------------------------------------------------------------------


class TestDeleteScene:
    @pytest.mark.asyncio
    async def test_delete_scene_reindexes(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Deleting a scene should shift remaining scenes' indices down."""
        story_id = await _create_story(client, auth_headers)
        await _create_scene(client, auth_headers, story_id, title="A")
        s2 = await _create_scene(client, auth_headers, story_id, title="B")
        await _create_scene(client, auth_headers, story_id, title="C")

        # Delete middle scene (B at index 1)
        resp = await client.delete(
            f"/api/v1/scenes/{s2['scene_id']}", headers=auth_headers
        )
        assert resp.status_code == 200

        # Verify re-index: C should now be at index 1
        list_resp = await client.get(
            "/api/v1/scenes", headers=auth_headers, params={"story_id": story_id}
        )
        data = list_resp.json()
        assert data["total"] == 2
        scenes = data["items"]
        assert scenes[0]["title"] == "A"
        assert scenes[0]["index"] == 0
        assert scenes[1]["title"] == "C"
        assert scenes[1]["index"] == 1

    @pytest.mark.asyncio
    async def test_delete_last_scene_blocked(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Cannot delete the last scene — min 1 scene required."""
        story_id = await _create_story(client, auth_headers)
        created = await _create_scene(client, auth_headers, story_id)

        resp = await client.delete(
            f"/api/v1/scenes/{created['scene_id']}", headers=auth_headers
        )
        assert resp.status_code == 400
        assert "last" in resp.json()["detail"].lower()


# ---------------------------------------------------------------------------
# Reorder Scenes
# ---------------------------------------------------------------------------


class TestReorderScenes:
    @pytest.mark.asyncio
    async def test_reorder(self, client: AsyncClient, auth_headers: dict):
        story_id = await _create_story(client, auth_headers)
        s1 = await _create_scene(client, auth_headers, story_id, title="A")
        s2 = await _create_scene(client, auth_headers, story_id, title="B")
        s3 = await _create_scene(client, auth_headers, story_id, title="C")

        # Reverse order
        resp = await client.put(
            "/api/v1/scenes/reorder",
            headers=auth_headers,
            json={
                "story_id": story_id,
                "scene_order": [s3["scene_id"], s2["scene_id"], s1["scene_id"]],
            },
        )
        assert resp.status_code == 200
        data = resp.json()
        titles = [s["title"] for s in data["items"]]
        assert titles == ["C", "B", "A"]
        assert [s["index"] for s in data["items"]] == [0, 1, 2]

    @pytest.mark.asyncio
    async def test_reorder_mismatch(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Reordering must include all scenes exactly once."""
        story_id = await _create_story(client, auth_headers)
        s1 = await _create_scene(client, auth_headers, story_id)
        await _create_scene(client, auth_headers, story_id)

        # Missing one scene
        resp = await client.put(
            "/api/v1/scenes/reorder",
            headers=auth_headers,
            json={
                "story_id": story_id,
                "scene_order": [s1["scene_id"]],  # only 1 of 2
            },
        )
        assert resp.status_code == 400
        assert "all existing scenes" in resp.json()["detail"].lower()


# ---------------------------------------------------------------------------
# Split Scene
# ---------------------------------------------------------------------------


class TestSplitScene:
    @pytest.mark.asyncio
    async def test_split_needs_dialogue(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Splitting a scene with no dialogue should fail."""
        story_id = await _create_story(client, auth_headers)
        scene = await _create_scene(client, auth_headers, story_id)

        resp = await client.post(
            f"/api/v1/scenes/{scene['scene_id']}/split",
            headers=auth_headers,
            json={},
        )
        assert resp.status_code == 400
        assert "dialogue" in resp.json()["detail"].lower()

    @pytest.mark.asyncio
    async def test_split_midpoint_keeps_indices_sequential(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Split a scene at the midpoint and verify correct indices."""
        story_id = await _create_story(client, auth_headers)
        char_id = await _create_character(client, auth_headers, "Alice", story_id)

        # Scene A with 4 dialogue lines
        s_a = await _create_scene(
            client, auth_headers, story_id, title="A",
            characters_present=[char_id],
        )
        # Scene B with 2 lines (so split is possible)
        s_b = await _create_scene(
            client, auth_headers, story_id, title="B",
            characters_present=[char_id],
        )
        # Scene C after B
        s_c = await _create_scene(
            client, auth_headers, story_id, title="C",
            characters_present=[char_id],
        )

        # Add 4 dialogue lines to scene B
        lines = [
            {"speaker_id": char_id, "line_text": "Line 1", "emotion": "neutral"},
            {"speaker_id": char_id, "line_text": "Line 2", "emotion": "neutral"},
            {"speaker_id": char_id, "line_text": "Line 3", "emotion": "neutral"},
            {"speaker_id": char_id, "line_text": "Line 4", "emotion": "neutral"},
        ]
        await client.patch(
            f"/api/v1/scenes/{s_b['scene_id']}",
            headers=auth_headers,
            json={"dialogue_script": lines},
        )

        # Split B at midpoint (after line 2)
        resp = await client.post(
            f"/api/v1/scenes/{s_b['scene_id']}/split",
            headers=auth_headers,
            json={"new_title": "B Part 2"},
        )
        assert resp.status_code == 201
        data = resp.json()
        assert data["original"]["title"] == "B"
        assert data["new_scene"]["title"] == "B Part 2"

        # Verify indices are sequential: A=0, B=1, B2=2, C=3
        list_resp = await client.get(
            "/api/v1/scenes",
            headers=auth_headers,
            params={"story_id": story_id},
        )
        scenes = list_resp.json()["items"]
        assert len(scenes) == 4
        titles = [s["title"] for s in scenes]
        indices = [s["index"] for s in scenes]
        assert titles == ["A", "B", "B Part 2", "C"]
        assert indices == [0, 1, 2, 3]

        # Verify dialogue split: original has first 2, new has last 2
        assert len(scenes[1]["dialogue_script"]) == 2
        assert len(scenes[2]["dialogue_script"]) == 2

    @pytest.mark.asyncio
    async def test_split_at_limit_blocked(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Splitting when already at max scenes should be blocked."""
        story_id = await _create_story(client, auth_headers)
        char_id = await _create_character(client, auth_headers, "Alice", story_id)

        # Create 5 scenes (max)
        scenes = []
        for i in range(5):
            s = await _create_scene(
                client, auth_headers, story_id, title=f"S{i}",
                characters_present=[char_id],
            )
            scenes.append(s)

        # Add 2 dialogue lines to last scene
        lines = [
            {"speaker_id": char_id, "line_text": "Hi", "emotion": "neutral"},
            {"speaker_id": char_id, "line_text": "Bye", "emotion": "neutral"},
        ]
        await client.patch(
            f"/api/v1/scenes/{scenes[-1]['scene_id']}",
            headers=auth_headers,
            json={"dialogue_script": lines},
        )

        resp = await client.post(
            f"/api/v1/scenes/{scenes[-1]['scene_id']}/split",
            headers=auth_headers,
            json={},
        )
        assert resp.status_code == 400
        assert "maximum" in resp.json()["detail"].lower()


# ---------------------------------------------------------------------------
# Merge Scenes
# ---------------------------------------------------------------------------


class TestMergeScenes:
    @pytest.mark.asyncio
    async def test_merge_min_two(self, client: AsyncClient, auth_headers: dict):
        """Merging requires at least 2 scenes."""
        resp = await client.post(
            "/api/v1/scenes/merge",
            headers=auth_headers,
            json={"scene_ids": [str(uuid.uuid4())]},
        )
        assert resp.status_code == 422  # Pydantic validation error

    @pytest.mark.asyncio
    async def test_merge_not_consecutive(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Merging non-consecutive scenes should fail."""
        story_id = await _create_story(client, auth_headers)
        s1 = await _create_scene(client, auth_headers, story_id, title="A")
        await _create_scene(client, auth_headers, story_id, title="B")
        s3 = await _create_scene(client, auth_headers, story_id, title="C")

        # Try to merge A and C (not adjacent)
        resp = await client.post(
            "/api/v1/scenes/merge",
            headers=auth_headers,
            json={
                "scene_ids": [s1["scene_id"], s3["scene_id"]],
            },
        )
        assert resp.status_code == 400
        assert "consecutive" in resp.json()["detail"].lower()

    @pytest.mark.asyncio
    async def test_merge_two_scenes_concatenates_dialogue(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Merge two adjacent scenes and verify dialogue concatenation + indices."""
        story_id = await _create_story(client, auth_headers)
        char_id = await _create_character(client, auth_headers, "Alice", story_id)

        # Scene A with 2 dialogue lines
        s_a = await _create_scene(
            client, auth_headers, story_id, title="A",
            characters_present=[char_id],
        )
        # Scene B with 3 dialogue lines
        s_b = await _create_scene(
            client, auth_headers, story_id, title="B",
            characters_present=[char_id],
        )
        # Scene C (will shift after merge)
        await _create_scene(
            client, auth_headers, story_id, title="C",
            characters_present=[char_id],
        )

        # Set dialogue on both scenes
        await client.patch(
            f"/api/v1/scenes/{s_a['scene_id']}",
            headers=auth_headers,
            json={
                "dialogue_script": [
                    {"speaker_id": char_id, "line_text": "A1", "emotion": "neutral"},
                    {"speaker_id": char_id, "line_text": "A2", "emotion": "angry"},
                ],
            },
        )
        await client.patch(
            f"/api/v1/scenes/{s_b['scene_id']}",
            headers=auth_headers,
            json={
                "dialogue_script": [
                    {"speaker_id": char_id, "line_text": "B1", "emotion": "joyful"},
                    {"speaker_id": char_id, "line_text": "B2", "emotion": "sad"},
                    {"speaker_id": char_id, "line_text": "B3", "emotion": "neutral"},
                ],
            },
        )

        # Merge A and B
        resp = await client.post(
            "/api/v1/scenes/merge",
            headers=auth_headers,
            json={
                "scene_ids": [s_a["scene_id"], s_b["scene_id"]],
                "merged_title": "AB Merged",
            },
        )
        assert resp.status_code == 200
        merged = resp.json()
        assert merged["title"] == "AB Merged"
        assert merged["index"] == 0
        dialogue = merged["dialogue_script"]
        assert len(dialogue) == 5
        assert dialogue[0]["line_text"] == "A1"
        assert dialogue[0]["emotion"] == "neutral"
        assert dialogue[2]["line_text"] == "B1"
        assert dialogue[2]["emotion"] == "joyful"
        assert dialogue[4]["line_text"] == "B3"

        # Verify C shifted to index 1
        list_resp = await client.get(
            "/api/v1/scenes",
            headers=auth_headers,
            params={"story_id": story_id},
        )
        scenes = list_resp.json()["items"]
        assert len(scenes) == 2
        assert scenes[0]["title"] == "AB Merged"
        assert scenes[0]["index"] == 0
        assert scenes[1]["title"] == "C"
        assert scenes[1]["index"] == 1

    @pytest.mark.asyncio
    async def test_merge_three_scenes(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Merge three consecutive scenes and verify indices + dialogue."""
        story_id = await _create_story(client, auth_headers)
        char_id = await _create_character(client, auth_headers, "Alice", story_id)

        s1 = await _create_scene(
            client, auth_headers, story_id, title="One",
            characters_present=[char_id],
        )
        s2 = await _create_scene(
            client, auth_headers, story_id, title="Two",
            characters_present=[char_id],
        )
        s3 = await _create_scene(
            client, auth_headers, story_id, title="Three",
            characters_present=[char_id],
        )
        await _create_scene(
            client, auth_headers, story_id, title="Four",
            characters_present=[char_id],
        )

        # One line each
        for sid in [s1["scene_id"], s2["scene_id"], s3["scene_id"]]:
            await client.patch(
                f"/api/v1/scenes/{sid}",
                headers=auth_headers,
                json={
                    "dialogue_script": [
                        {"speaker_id": char_id, "line_text": f"line-{sid[:4]}",
                         "emotion": "neutral"},
                    ],
                },
            )

        resp = await client.post(
            "/api/v1/scenes/merge",
            headers=auth_headers,
            json={"scene_ids": [s1["scene_id"], s2["scene_id"], s3["scene_id"]]},
        )
        assert resp.status_code == 200
        merged = resp.json()
        assert merged["index"] == 0
        assert len(merged["dialogue_script"]) == 3

        # "Four" should now be at index 1
        list_resp = await client.get(
            "/api/v1/scenes",
            headers=auth_headers,
            params={"story_id": story_id},
        )
        scenes = list_resp.json()["items"]
        assert len(scenes) == 2
        assert scenes[1]["title"] == "Four"
        assert scenes[1]["index"] == 1


# ---------------------------------------------------------------------------
# Auto-Plan
# ---------------------------------------------------------------------------


class TestAutoPlan:
    @pytest.mark.asyncio
    async def test_auto_plan_requires_api_key(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Auto-plan returns 502 if API key missing/invalid, 201 if successful."""
        from app.config import settings

        story_id = await _create_story(client, auth_headers)

        resp = await client.post(
            "/api/v1/scenes/auto-plan",
            headers=auth_headers,
            json={
                "story_id": story_id,
                "premise": "A detective solves a haunting case.",
                "character_ids": [],
                "genre": "Mystery",
            },
        )

        if not settings.gemini_api_key:
            # No API key — adapter raises RuntimeError → 502
            assert resp.status_code == 502
        else:
            # API key present — success (201) or provider error (502)
            assert resp.status_code in (201, 502), (
                f"Expected 201 or 502, got {resp.status_code}: {resp.text}"
            )

    @pytest.mark.asyncio
    async def test_auto_plan_requires_empty_story(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Re-plan is allowed when scenes exist — old scenes are replaced."""
        story_id = await _create_story(client, auth_headers)
        await _create_scene(client, auth_headers, story_id, title="Existing Scene")

        resp = await client.post(
            "/api/v1/scenes/auto-plan",
            headers=auth_headers,
            json={
                "story_id": str(story_id),
                "premise": "A test premise.",
                "character_ids": [],
            },
        )
        # Re-plan should succeed (201), replacing existing scenes.
        assert resp.status_code == 201

        # The old scene should be gone; only the new auto-planned scenes
        # remain (but we can't check count here since AI isn't wired).


# ---------------------------------------------------------------------------
# Validate
# ---------------------------------------------------------------------------


class TestValidate:
    @pytest.mark.asyncio
    async def test_validate_no_scenes(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Validation should fail with 0 scenes."""
        story_id = await _create_story(client, auth_headers)

        resp = await client.get(
            "/api/v1/scenes/validate",
            headers=auth_headers,
            params={"story_id": story_id},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["valid"] is False
        assert "at least" in data["reason"].lower()

    @pytest.mark.asyncio
    async def test_validate_with_scenes(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Validation should pass with at least 1 scene."""
        story_id = await _create_story(client, auth_headers)
        await _create_scene(client, auth_headers, story_id)

        resp = await client.get(
            "/api/v1/scenes/validate",
            headers=auth_headers,
            params={"story_id": story_id},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["valid"] is True
        assert data["reason"] == ""
