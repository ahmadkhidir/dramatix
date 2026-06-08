"""Tests for story CRUD API endpoints."""

import pytest
from httpx import AsyncClient


class TestCreateStory:
    @pytest.mark.asyncio
    async def test_create_story_requires_auth(self, client: AsyncClient):
        response = await client.post("/api/v1/stories", json={"title": "Test"})
        assert response.status_code == 401

    @pytest.mark.asyncio
    async def test_create_story_minimal(
        self, client: AsyncClient, auth_headers: dict
    ):
        response = await client.post(
            "/api/v1/stories", headers=auth_headers, json={"title": "My First Story"}
        )
        assert response.status_code == 201
        data = response.json()
        assert data["title"] == "My First Story"
        assert data["status"] == "draft"
        assert data["model_selection"] == "Spotlight"

    @pytest.mark.asyncio
    async def test_create_story_full(
        self, client: AsyncClient, auth_headers: dict
    ):
        response = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={
                "title": "The Confrontation",
                "premise": "Two rivals meet for the last time.",
                "genre": "Drama",
                "audience": "Adults",
                "dialogue_style": "dramatic",
                "model_selection": "Spotlight",
                "aspect_ratio": "16:9",
                "language": "en",
            },
        )
        assert response.status_code == 201
        data = response.json()
        assert data["genre"] == "Drama"
        assert data["aspect_ratio"] == "16:9"


class TestListStories:
    @pytest.mark.asyncio
    async def test_list_empty(self, client: AsyncClient, auth_headers: dict):
        response = await client.get("/api/v1/stories", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert data["total"] == 0
        assert data["items"] == []

    @pytest.mark.asyncio
    async def test_list_with_stories(
        self, client: AsyncClient, auth_headers: dict
    ):
        for i in range(3):
            await client.post(
                "/api/v1/stories",
                headers=auth_headers,
                json={"title": f"Story {i}"},
            )
        response = await client.get("/api/v1/stories", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert data["total"] == 3
        assert len(data["items"]) == 3

    @pytest.mark.asyncio
    async def test_list_filter_by_status(
        self, client: AsyncClient, auth_headers: dict
    ):
        await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Draft Story"},
        )
        response = await client.get(
            "/api/v1/stories",
            headers=auth_headers,
            params={"status": "draft"},
        )
        assert response.status_code == 200
        assert response.json()["total"] == 1

        response = await client.get(
            "/api/v1/stories",
            headers=auth_headers,
            params={"status": "completed"},
        )
        assert response.status_code == 200
        assert response.json()["total"] == 0

    @pytest.mark.asyncio
    async def test_list_search(self, client: AsyncClient, auth_headers: dict):
        await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Space Adventure", "premise": "A journey to Mars"},
        )
        await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Ocean Mystery", "premise": "Deep sea secrets"},
        )
        response = await client.get(
            "/api/v1/stories",
            headers=auth_headers,
            params={"search": "space"},
        )
        assert response.json()["total"] == 1

        response = await client.get(
            "/api/v1/stories",
            headers=auth_headers,
            params={"search": "mars"},
        )
        assert response.json()["total"] == 1


class TestGetStory:
    @pytest.mark.asyncio
    async def test_get_story(self, client: AsyncClient, auth_headers: dict):
        create_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Test Story"},
        )
        story_id = create_resp.json()["story_id"]
        response = await client.get(
            f"/api/v1/stories/{story_id}", headers=auth_headers
        )
        assert response.status_code == 200
        assert response.json()["title"] == "Test Story"

    @pytest.mark.asyncio
    async def test_get_story_not_found(
        self, client: AsyncClient, auth_headers: dict
    ):
        response = await client.get(
            "/api/v1/stories/00000000-0000-0000-0000-000000000000",
            headers=auth_headers,
        )
        assert response.status_code == 404


class TestUpdateStory:
    @pytest.mark.asyncio
    async def test_update_story(self, client: AsyncClient, auth_headers: dict):
        create_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Original Title"},
        )
        story_id = create_resp.json()["story_id"]
        response = await client.patch(
            f"/api/v1/stories/{story_id}",
            headers=auth_headers,
            json={"title": "New Title", "genre": "Comedy"},
        )
        assert response.status_code == 200
        data = response.json()
        assert data["title"] == "New Title"
        assert data["genre"] == "Comedy"
        assert data["status"] == "draft"


class TestDeleteStory:
    @pytest.mark.asyncio
    async def test_delete_story(self, client: AsyncClient, auth_headers: dict):
        create_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "To Delete"},
        )
        story_id = create_resp.json()["story_id"]
        response = await client.delete(
            f"/api/v1/stories/{story_id}", headers=auth_headers
        )
        assert response.status_code == 200
        list_resp = await client.get("/api/v1/stories", headers=auth_headers)
        assert list_resp.json()["total"] == 0


class TestDuplicateStory:
    @pytest.mark.asyncio
    async def test_duplicate_story(
        self, client: AsyncClient, auth_headers: dict
    ):
        create_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Original", "genre": "Drama"},
        )
        story_id = create_resp.json()["story_id"]
        response = await client.post(
            f"/api/v1/stories/{story_id}/duplicate",
            headers=auth_headers,
        )
        assert response.status_code == 201
        data = response.json()
        assert data["title"] == "Original (Copy)"
        assert data["status"] == "draft"
        assert data["story_id"] != story_id
        list_resp = await client.get("/api/v1/stories", headers=auth_headers)
        assert list_resp.json()["total"] == 2

    @pytest.mark.asyncio
    async def test_duplicate_deep_copies_characters_and_scenes(
        self, client: AsyncClient, auth_headers: dict
    ):
        """Deep copy: duplicate copies all characters and scenes with new UUIDs."""
        # 1. Create a story with characters
        create_resp = await client.post(
            "/api/v1/stories",
            headers=auth_headers,
            json={"title": "Story with cast", "genre": "Drama"},
        )
        story_id = create_resp.json()["story_id"]

        # 2. Add two characters to the story
        char1_resp = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={
                "name": "Hero",
                "role": "protagonist",
                "story_id": story_id,
            },
        )
        char2_resp = await client.post(
            "/api/v1/characters",
            headers=auth_headers,
            json={
                "name": "Villain",
                "role": "antagonist",
                "story_id": story_id,
            },
        )
        char1_id = char1_resp.json()["character_id"]
        char2_id = char2_resp.json()["character_id"]

        # 3. Add a scene with dialogue referencing those characters
        scene_resp = await client.post(
            "/api/v1/scenes",
            headers=auth_headers,
            json={
                "story_id": story_id,
                "title": "Opening Scene",
                "characters_present": [char1_id, char2_id],
                "primary_speaker": char1_id,
                "primary_listener": char2_id,
                "setting": {"location": "Tavern", "time": "Evening"},
                "dialogue_script": [
                    {
                        "speaker_id": char1_id,
                        "line_text": "We meet again.",
                        "emotion": "tense",
                    },
                    {
                        "speaker_id": char2_id,
                        "line_text": "You shouldn't have come.",
                        "emotion": "angry",
                    },
                ],
            },
        )
        assert scene_resp.status_code == 201
        scene_data = scene_resp.json()

        # 4. Duplicate the story
        dup_resp = await client.post(
            f"/api/v1/stories/{story_id}/duplicate",
            headers=auth_headers,
        )
        assert dup_resp.status_code == 201
        new_story_id = dup_resp.json()["story_id"]

        # 5. Verify characters were deep-copied
        char_list = await client.get(
            "/api/v1/characters",
            headers=auth_headers,
            params={"story_id": new_story_id},
        )
        assert char_list.status_code == 200
        new_characters = char_list.json()["items"]
        assert len(new_characters) == 2
        new_names = {c["name"] for c in new_characters}
        assert new_names == {"Hero", "Villain"}

        # New characters have different IDs, same user_id
        for nc in new_characters:
            assert nc["character_id"] not in (char1_id, char2_id)
            assert nc["is_cast_member"] is False

        # 6. Verify scenes were deep-copied
        scene_list = await client.get(
            "/api/v1/scenes",
            headers=auth_headers,
            params={"story_id": new_story_id},
        )
        assert scene_list.status_code == 200
        new_scenes = scene_list.json()["items"]
        assert len(new_scenes) == 1
        new_scene = new_scenes[0]
        assert new_scene["title"] == "Opening Scene"
        assert new_scene["story_id"] == new_story_id
        assert new_scene["scene_id"] != scene_data["scene_id"]
        assert new_scene["index"] == 0

        # 7. Verify character UUIDs in scenes were remapped to new IDs
        new_char_ids = {c["character_id"] for c in new_characters}
        for pc in new_scene["characters_present"]:
            assert pc in new_char_ids

        # primary_speaker and primary_listener should reference the new characters
        assert new_scene["primary_speaker"] in new_char_ids
        assert new_scene["primary_listener"] in new_char_ids

        # 8. Verify dialogue script speaker_ids were remapped
        for line in new_scene["dialogue_script"]:
            assert line["speaker_id"] in new_char_ids
            assert line["speaker_id"] not in (char1_id, char2_id)

        # 9. Verify original story is unchanged
        orig_chars = await client.get(
            "/api/v1/characters",
            headers=auth_headers,
            params={"story_id": story_id},
        )
        assert len(orig_chars.json()["items"]) == 2
