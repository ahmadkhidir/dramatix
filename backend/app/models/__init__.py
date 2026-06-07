"""SQLModel ORM classes — each class serves as DB table, API schema, and OpenAPI contract.

See `docs/Dramatix/schema.md` for the canonical data model (JSON Schema 2020-12).
Models are implemented feature-by-feature per the roadmap slices.
"""

from sqlmodel import SQLModel

# All models must be imported here so Alembic can detect their table metadata.
from app.models.character import Character as Character
from app.models.character_ref import CharacterRef as CharacterRef
from app.models.model_provider import ModelProvider as ModelProvider
from app.models.scene import Scene as Scene
from app.models.story import Story as Story
from app.models.user import User as User


class Base(SQLModel):
    """Base class for all SQLModel entities."""
