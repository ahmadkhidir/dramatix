"""Tests for user profile API endpoints."""

import pytest
from httpx import AsyncClient


class TestHealth:
    @pytest.mark.asyncio
    async def test_health_no_auth(self, client: AsyncClient):
        response = await client.get("/api/v1/health")
        assert response.status_code == 200
        assert response.json()["status"] == "ok"


class TestUserProfile:
    @pytest.mark.asyncio
    async def test_get_profile_requires_auth(self, client: AsyncClient):
        response = await client.get("/api/v1/users/me")
        assert response.status_code == 401

    @pytest.mark.asyncio
    async def test_get_profile_creates_user(
        self, client: AsyncClient, auth_headers: dict
    ):
        response = await client.get("/api/v1/users/me", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert data["email"] == "director@dramatix.local"
        assert "user_id" in data

    @pytest.mark.asyncio
    async def test_get_profile_idempotent(
        self, client: AsyncClient, auth_headers: dict
    ):
        r1 = await client.get("/api/v1/users/me", headers=auth_headers)
        r2 = await client.get("/api/v1/users/me", headers=auth_headers)
        assert r1.json()["user_id"] == r2.json()["user_id"]

    @pytest.mark.asyncio
    async def test_patch_display_name(
        self, client: AsyncClient, auth_headers: dict
    ):
        await client.get("/api/v1/users/me", headers=auth_headers)
        response = await client.patch(
            "/api/v1/users/me",
            headers=auth_headers,
            json={"display_name": "Director K."},
        )
        assert response.status_code == 200
        assert response.json()["display_name"] == "Director K."

    @pytest.mark.asyncio
    async def test_patch_preferences_merge(
        self, client: AsyncClient, auth_headers: dict
    ):
        await client.patch(
            "/api/v1/users/me",
            headers=auth_headers,
            json={"preferences": {"theme": "dark"}},
        )
        response = await client.patch(
            "/api/v1/users/me",
            headers=auth_headers,
            json={"preferences": {"notifications": False}},
        )
        assert response.status_code == 200
        prefs = response.json()["preferences"]
        assert prefs["theme"] == "dark"
        assert prefs["notifications"] is False

    @pytest.mark.asyncio
    async def test_delete_account(
        self, client: AsyncClient, auth_headers: dict
    ):
        await client.get("/api/v1/users/me", headers=auth_headers)
        response = await client.delete("/api/v1/users/me", headers=auth_headers)
        assert response.status_code == 200
        assert "deleted" in response.json()["message"].lower()
