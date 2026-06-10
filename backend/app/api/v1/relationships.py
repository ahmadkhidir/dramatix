"""Relationship API endpoints — CRUD and AI auto-generation for character relationships.

Routes:
  GET    /api/v1/stories/{story_id}/relationships              — list relationships for a story
  POST   /api/v1/stories/{story_id}/relationships              — create a relationship
  PATCH  /api/v1/stories/{story_id}/relationships/{rel_id}     — update relationship description
  DELETE /api/v1/stories/{story_id}/relationships/{rel_id}     — delete a relationship
  POST   /api/v1/stories/{story_id}/relationships/auto-generate — AI generate all relationships
"""

import uuid
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.gemini_adapter import GeminiAdapter
from app.database import get_db
from app.dependencies.auth import get_current_user
from app.models.character_relationship import CharacterRelationship
from app.services.character_relationship_service import CharacterRelationshipService
from app.services.character_service import CharacterService
from app.services.story_service import StoryService

router = APIRouter(prefix="/stories")


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _get_user_id(token: dict) -> uuid.UUID:
    """Extract the user UUID from a Firebase token.

    Uses a stable UUID derived from the Firebase UID.
    """
    firebase_uid = token["uid"]
    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    return uuid.uuid5(namespace, firebase_uid)


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class RelationshipCreateRequest(BaseModel):
    """Fields for creating a new character relationship."""

    from_character_id: uuid.UUID = Field(
        description="Subject character UUID (who holds this perspective)"
    )
    to_character_id: uuid.UUID = Field(
        description="Target character UUID (who the relationship is directed toward)"
    )
    description: str = Field(
        default="",
        max_length=500,
        description="Free-text description of the dynamic",
    )


class RelationshipUpdateRequest(BaseModel):
    """Fields for updating a relationship description."""

    description: str = Field(
        max_length=500,
        description="Updated description of the dynamic",
    )


class RelationshipResponse(BaseModel):
    """Public relationship representation."""

    relationship_id: uuid.UUID
    story_id: uuid.UUID
    from_character_id: uuid.UUID
    to_character_id: uuid.UUID
    description: str
    created_at: str
    from_character_name: Optional[str] = None
    to_character_name: Optional[str] = None

    class Config:
        from_attributes = True


class RelationshipListResponse(BaseModel):
    """List of relationships with metadata."""

    relationships: list[RelationshipResponse]
    total: int


# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------


async def _build_response(
    rel: CharacterRelationship,
    char_svc: CharacterService,
) -> RelationshipResponse:
    """Build a RelationshipResponse with denormalized character names."""
    from_char = await char_svc.get_by_id(rel.from_character_id)
    to_char = await char_svc.get_by_id(rel.to_character_id)
    return RelationshipResponse(
        relationship_id=rel.relationship_id,
        story_id=rel.story_id,
        from_character_id=rel.from_character_id,
        to_character_id=rel.to_character_id,
        description=rel.description,
        created_at=rel.created_at.isoformat(),
        from_character_name=from_char.name if from_char else None,
        to_character_name=to_char.name if to_char else None,
    )


# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------


@router.get(
    "/{story_id}/relationships",
    response_model=RelationshipListResponse,
    summary="List relationships for a story",
)
async def list_relationships(
    story_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    token: dict = Depends(get_current_user),
):
    """Get all character relationships for a story.

    Verifies the story belongs to the current user.
    Returns an empty list if the story has no relationships.
    """
    # Verify story ownership
    story_svc = StoryService(db)
    story = await story_svc.get_by_id(story_id, user_id=_get_user_id(token))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found.",
        )

    rel_svc = CharacterRelationshipService(db)
    char_svc = CharacterService(db)
    relationships = await rel_svc.list_by_story(story_id)

    items = [await _build_response(r, char_svc) for r in relationships]

    return RelationshipListResponse(relationships=items, total=len(items))


@router.post(
    "/{story_id}/relationships",
    response_model=RelationshipResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a character relationship",
)
async def create_relationship(
    story_id: uuid.UUID,
    request: RelationshipCreateRequest,
    db: AsyncSession = Depends(get_db),
    token: dict = Depends(get_current_user),
):
    """Create a directional relationship between two characters in a story.

    Both characters must belong to the same story.
    A relationship from the same character pair cannot be duplicated.
    """
    # Verify story ownership
    story_svc = StoryService(db)
    story = await story_svc.get_by_id(story_id, user_id=_get_user_id(token))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found.",
        )

    # Verify both characters exist and belong to this story
    char_svc = CharacterService(db)
    from_char = await char_svc.get_by_id(request.from_character_id)
    to_char = await char_svc.get_by_id(request.to_character_id)

    if from_char is None or to_char is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="One or both characters not found.",
        )
    if from_char.story_id != story_id or to_char.story_id != story_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Both characters must belong to this story.",
        )

    # Create the relationship
    rel_svc = CharacterRelationshipService(db)
    try:
        relationship = await rel_svc.create(
            story_id=story_id,
            from_character_id=request.from_character_id,
            to_character_id=request.to_character_id,
            description=request.description,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=str(e),
        )

    return await _build_response(relationship, char_svc)


@router.patch(
    "/{story_id}/relationships/{relationship_id}",
    response_model=RelationshipResponse,
    summary="Update a relationship description",
)
async def update_relationship(
    story_id: uuid.UUID,
    relationship_id: uuid.UUID,
    request: RelationshipUpdateRequest,
    db: AsyncSession = Depends(get_db),
    token: dict = Depends(get_current_user),
):
    """Update the description of a character relationship."""
    # Verify story ownership
    story_svc = StoryService(db)
    story = await story_svc.get_by_id(story_id, user_id=_get_user_id(token))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found.",
        )

    rel_svc = CharacterRelationshipService(db)
    relationship = await rel_svc.update(
        relationship_id=relationship_id,
        description=request.description,
    )
    if relationship is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Relationship not found.",
        )

    char_svc = CharacterService(db)
    return await _build_response(relationship, char_svc)


@router.delete(
    "/{story_id}/relationships/{relationship_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a character relationship",
)
async def delete_relationship(
    story_id: uuid.UUID,
    relationship_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    token: dict = Depends(get_current_user),
):
    """Delete a relationship between two characters."""
    # Verify story ownership
    story_svc = StoryService(db)
    story = await story_svc.get_by_id(story_id, user_id=_get_user_id(token))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found.",
        )

    rel_svc = CharacterRelationshipService(db)
    deleted = await rel_svc.delete(relationship_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Relationship not found.",
        )


@router.post(
    "/{story_id}/relationships/auto-generate",
    response_model=RelationshipListResponse,
    status_code=status.HTTP_201_CREATED,
    summary="AI generate all relationships for a story",
)
async def auto_generate_relationships(
    story_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    token: dict = Depends(get_current_user),
):
    """Auto-generate relationships between all characters from the story premise.

    Uses the Gemini text adapter to generate plausible relationship dynamics.
    Existing relationships for this story are replaced.
    Requires at least 2 characters in the story.
    """
    # Verify story ownership
    story_svc = StoryService(db)
    story = await story_svc.get_by_id(story_id, user_id=_get_user_id(token))
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Story not found.",
        )

    # Get characters for this story
    char_svc = CharacterService(db)
    characters = await char_svc.list_by_story(story_id)
    if len(characters) < 2:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="At least 2 characters are required to auto-generate relationships.",
        )

    # Build the text adapter
    try:
        text_adapter = GeminiAdapter()
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"AI provider unavailable: {e}",
        )

    # Generate relationships
    rel_svc = CharacterRelationshipService(db)
    try:
        relationships = await rel_svc.auto_generate(
            story_id=story_id,
            premise=story.premise,
            characters=list(characters),
            text_adapter=text_adapter,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    items = [await _build_response(r, char_svc) for r in relationships]

    return RelationshipListResponse(relationships=items, total=len(items))
