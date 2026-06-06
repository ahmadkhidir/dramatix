"""Pytest fixtures for API tests.

Provides:
- An in-memory SQLite database for isolated test runs
- Async client with auth header injection
- Fixtures that reset state between tests
"""

from typing import AsyncGenerator

import pytest
from httpx import ASGITransport, AsyncClient
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlmodel import SQLModel

from app.database import _async_sessionmaker, _engine, get_db
from app.main import app

# Use in-memory SQLite for tests (no PostgreSQL required)
TEST_DATABASE_URL = "sqlite+aiosqlite:///:memory:"


@pytest.fixture(scope="function", autouse=True)
async def _reset_db():
    """Create fresh tables before each test."""
    engine = create_async_engine(TEST_DATABASE_URL, echo=False)

    # Override the global engine for this test
    import app.database as db_module

    db_module._engine = engine

    async with engine.begin() as conn:
        await conn.run_sync(SQLModel.metadata.create_all)

    yield

    # Clean up
    async with engine.begin() as conn:
        await conn.run_sync(SQLModel.metadata.drop_all)
    await engine.dispose()
    db_module._engine = None
    db_module._async_sessionmaker = None


@pytest.fixture
async def session() -> AsyncGenerator[AsyncSession, None]:
    """Yield an async session connected to the test database."""
    engine = create_async_engine(TEST_DATABASE_URL, echo=False)
    test_sessionmaker = async_sessionmaker(
        engine, class_=AsyncSession, expire_on_commit=False
    )
    async with test_sessionmaker() as s:
        yield s
    await engine.dispose()


@pytest.fixture
async def client() -> AsyncGenerator[AsyncClient, None]:
    """Create an async test client."""
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as ac:
        yield ac


@pytest.fixture
def auth_headers() -> dict:
    """Mock auth headers (triggers mock Firebase token verification)."""
    return {"Authorization": "Bearer test-token-abc"}
