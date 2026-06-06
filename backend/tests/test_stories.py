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
