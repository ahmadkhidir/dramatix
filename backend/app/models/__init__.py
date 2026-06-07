"""SQLModel ORM classes — each class serves as DB table, API schema, and OpenAPI contract.

See `docs/Dramatix/schema.md` for the canonical data model (JSON Schema 2020-12).
Models will be implemented feature-by-feature per the roadmap slices.
"""

from sqlmodel import SQLModel

from app.models.model_provider import ModelProvider as ModelProvider


class Base(SQLModel):
    """Base class for all SQLModel entities."""
