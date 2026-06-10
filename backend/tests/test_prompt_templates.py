"""Unit tests for PromptTemplate model and async_get_templates.

Tests the DB-backed prompt template storage (Slice 1.7 infra)
and ensures the fallback to hardcoded templates works correctly.
"""

import pytest
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker
from sqlmodel import SQLModel

from app.database import get_engine
from app.models.prompt_template import PromptTemplate
from app.services.prompt_builder import PROMPT_TEMPLATES, async_get_templates


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------


@pytest.fixture
async def db_session():
    """Yield an async session connected to the test database.

    Uses the engine set by conftest's _reset_db fixture (autouse),
    which already creates all tables via SQLModel.metadata.create_all.
    """
    engine = get_engine()
    maker = async_sessionmaker(engine, class_=AsyncSession, expire_on_commit=False)
    async with maker() as session:
        yield session


@pytest.fixture
async def seeded_session(db_session: AsyncSession) -> AsyncSession:
    """Seed the database with the 5 preset prompt templates."""
    presets = [
        PromptTemplate(
            name="Balanced",
            description="A balanced mix.",
            stage1_intensity="medium",
            stage2_intensity="medium",
            sort_order=0,
            is_active=True,
        ),
        PromptTemplate(
            name="Visual Focus",
            description="Rich environmental detail.",
            stage1_intensity="high",
            stage2_intensity="low",
            sort_order=1,
            is_active=True,
        ),
        PromptTemplate(
            name="Performance Focus",
            description="Expressive character animation.",
            stage1_intensity="low",
            stage2_intensity="high",
            sort_order=2,
            is_active=True,
        ),
        PromptTemplate(
            name="Quick & Simple",
            description="Minimal style for drafts.",
            stage1_intensity="minimal",
            stage2_intensity="minimal",
            sort_order=3,
            is_active=True,
        ),
        PromptTemplate(
            name="Cinematic",
            description="Full cinematic direction.",
            stage1_intensity="high",
            stage2_intensity="high",
            sort_order=4,
            is_active=True,
        ),
    ]
    for t in presets:
        db_session.add(t)
    await db_session.commit()
    return db_session


@pytest.fixture
async def inactive_template_session(db_session: AsyncSession) -> AsyncSession:
    """Seed with one active and one inactive template."""
    db_session.add(
        PromptTemplate(
            name="Active Template",
            description="Should appear.",
            stage1_intensity="high",
            stage2_intensity="high",
            sort_order=0,
            is_active=True,
        )
    )
    db_session.add(
        PromptTemplate(
            name="Inactive Template",
            description="Should NOT appear.",
            stage1_intensity="minimal",
            stage2_intensity="minimal",
            sort_order=1,
            is_active=False,
        )
    )
    await db_session.commit()
    return db_session


# ---------------------------------------------------------------------------
# Model Tests
# ---------------------------------------------------------------------------


class TestPromptTemplateModel:
    """Tests for the PromptTemplate SQLModel entity."""

    async def test_create_prompt_template(self, db_session: AsyncSession):
        """Should create and persist a PromptTemplate record."""
        template = PromptTemplate(
            name="Test Template",
            description="A test template.",
            stage1_intensity="medium",
            stage2_intensity="high",
            sort_order=0,
        )
        db_session.add(template)
        await db_session.commit()
        await db_session.refresh(template)

        assert template.template_id is not None
        assert template.name == "Test Template"
        assert template.stage1_intensity == "medium"
        assert template.stage2_intensity == "high"
        assert template.is_active is True
        assert template.created_at is not None

    async def test_default_values(self, db_session: AsyncSession):
        """Should set sensible defaults for new templates."""
        template = PromptTemplate(name="Defaults Test")
        db_session.add(template)
        await db_session.commit()
        await db_session.refresh(template)

        assert template.stage1_intensity == "medium"
        assert template.stage2_intensity == "medium"
        assert template.sort_order == 0
        assert template.is_active is True

    async def test_query_active_templates(
        self, inactive_template_session: AsyncSession
    ):
        """Should only return active templates."""
        result = await inactive_template_session.execute(
            select(PromptTemplate).where(
                PromptTemplate.is_active.is_(True)
            )
        )
        active = result.scalars().all()
        assert len(active) == 1
        assert active[0].name == "Active Template"

    async def test_query_inactive_excluded(
        self, inactive_template_session: AsyncSession
    ):
        """Inactive templates should be excluded from active queries."""
        result = await inactive_template_session.execute(
            select(PromptTemplate).where(
                PromptTemplate.is_active.is_(False)
            )
        )
        inactive = result.scalars().all()
        assert len(inactive) == 1
        assert inactive[0].name == "Inactive Template"

    async def test_sort_order_affects_ordering(
        self, seeded_session: AsyncSession
    ):
        """Templates should be returned in sort_order."""
        result = await seeded_session.execute(
            select(PromptTemplate)
            .where(PromptTemplate.is_active.is_(True))
            .order_by(PromptTemplate.sort_order)
        )
        templates = result.scalars().all()
        assert len(templates) == 5
        assert templates[0].name == "Balanced"
        assert templates[-1].name == "Cinematic"


# ---------------------------------------------------------------------------
# async_get_templates Tests
# ---------------------------------------------------------------------------


class TestAsyncGetTemplates:
    """Tests for the DB-backed template loader with fallback."""

    async def test_loads_from_db_when_seeded(
        self, seeded_session: AsyncSession
    ):
        """Should return templates from the database when available."""
        templates = await async_get_templates(seeded_session)

        assert len(templates) == 5
        assert templates[0]["name"] == "Balanced"
        assert templates[0]["id"]  # UUID string
        assert templates[0]["stage1_intensity"] == "medium"
        assert templates[0]["stage2_intensity"] == "medium"

    async def test_falls_back_when_table_empty(
        self, db_session: AsyncSession
    ):
        """Should return hardcoded PROMPT_TEMPLATES when DB has no data."""
        templates = await async_get_templates(db_session)

        # When table is empty, fallback to Python constants
        assert len(templates) == len(PROMPT_TEMPLATES)
        assert templates[0]["id"] == PROMPT_TEMPLATES[0]["id"]

    async def test_only_returns_active_templates(
        self, inactive_template_session: AsyncSession
    ):
        """Should exclude inactive templates from results."""
        templates = await async_get_templates(inactive_template_session)

        assert len(templates) == 1
        assert templates[0]["name"] == "Active Template"

    async def test_template_dict_structure(
        self, seeded_session: AsyncSession
    ):
        """Each returned template dict should have all required keys."""
        templates = await async_get_templates(seeded_session)

        for t in templates:
            assert "id" in t
            assert "name" in t
            assert "description" in t
            assert "stage1_intensity" in t
            assert "stage2_intensity" in t


# ---------------------------------------------------------------------------
# Fallback Test (Python constants)
# ---------------------------------------------------------------------------


class TestFallbackConstants:
    """Verify the hardcoded PROMPT_TEMPLATES are consistent."""

    def test_presets_have_valid_intensities(self):
        """All presets should use valid intensity values."""
        valid = {"minimal", "low", "medium", "high"}
        for t in PROMPT_TEMPLATES:
            assert t["stage1_intensity"] in valid, (
                f"{t['id']}: invalid stage1_intensity '{t['stage1_intensity']}'"
            )
            assert t["stage2_intensity"] in valid, (
                f"{t['id']}: invalid stage2_intensity '{t['stage2_intensity']}'"
            )

    def test_presets_have_unique_ids(self):
        """Template IDs should be unique."""
        ids = [t["id"] for t in PROMPT_TEMPLATES]
        assert len(ids) == len(set(ids))

    def test_all_five_presets_present(self):
        """The five preset templates should all be defined."""
        expected_ids = {
            "balanced",
            "visual_focus",
            "performance_focus",
            "fast",
            "cinematic",
        }
        actual_ids = {t["id"] for t in PROMPT_TEMPLATES}
        assert actual_ids == expected_ids
