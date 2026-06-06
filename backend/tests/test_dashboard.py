"""Tests for Dashboard aggregation endpoint."""

import pytest
from httpx import AsyncClient


class TestDashboard:
    @pytest.mark.asyncio
    async def test_dashboard_requires_auth(self, client: AsyncClient):
        response = await client.get("/api/v1/dashboard")
        assert response.status_code == 401

    @pytest.mark.asyncio
    async def test_dashboard_empty(self, client: AsyncClient, auth_headers: dict):
        response = await client.get("/api/v1/dashboard", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert data["story_count"] == 0
        assert data["recent_stories"] == []
        assert data["credit_balance"] == 3
        assert len(data["templates"]) >= 4

    @pytest.mark.asyncio
    async def test_dashboard_with_stories(
        self, client: AsyncClient, auth_headers: dict
    ):
        for i in range(3):
            await client.post(
                "/api/v1/stories",
                headers=auth_headers,
                json={"title": f"Story {i}"},
            )
        response = await client.get("/api/v1/dashboard", headers=auth_headers)
        assert response.status_code == 200
        data = response.json()
        assert data["story_count"] == 3
        assert len(data["recent_stories"]) == 3
        assert len(data["templates"]) == 6
