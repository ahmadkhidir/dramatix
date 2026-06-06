"""Async database engine and session management.

Provides an async SQLAlchemy engine backed by asyncpg,
a session factory for FastAPI dependency injection,
and utilities for creating tables and running migrations.
"""

from typing import AsyncGenerator

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlmodel import SQLModel

from app.config import settings

# ---------------------------------------------------------------------------
# Engine
# ---------------------------------------------------------------------------

_engine = None


def get_engine():
    """Get or create the async SQLAlchemy engine.

    The engine is lazily created on first call and reused globally.
    In Lambda deployments, each cold start creates a fresh engine.

    Returns:
        sqlalchemy.ext.asyncio.AsyncEngine
    """
    global _engine
    if _engine is None:
        _engine = create_async_engine(
            settings.database_url,
            echo=False,
            pool_size=settings.database_pool_size,
            max_overflow=settings.database_pool_overflow,
            pool_pre_ping=True,
        )
    return _engine


# ---------------------------------------------------------------------------
# Session factory
# ---------------------------------------------------------------------------

_async_sessionmaker = None


def _get_sessionmaker():
    global _async_sessionmaker
    if _async_sessionmaker is None:
        _async_sessionmaker = async_sessionmaker(
            get_engine(),
            class_=AsyncSession,
            expire_on_commit=False,
        )
    return _async_sessionmaker


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """Yield an async database session.

    Used as a FastAPI dependency. Sessions are automatically
    closed when the request completes.

    Yields:
        AsyncSession: A SQLAlchemy async session connected to PostgreSQL.
    """
    sessionmaker = _get_sessionmaker()
    async with sessionmaker() as session:
        try:
            yield session
        finally:
            await session.close()


# ---------------------------------------------------------------------------
# Table creation (for dev / testing — use Alembic in production)
# ---------------------------------------------------------------------------


async def create_tables():
    """Create all SQLModel tables if they don't exist.

    In production, use Alembic migrations instead.
    This is a convenience for local development and CI.
    """
    engine = get_engine()
    async with engine.begin() as conn:
        await conn.run_sync(SQLModel.metadata.create_all)


async def dispose_engine():
    """Close the database engine and release all connections.

    Call during application shutdown or Lambda cleanup.
    """
    global _engine, _async_sessionmaker
    if _engine is not None:
        await _engine.dispose()
        _engine = None
        _async_sessionmaker = None
