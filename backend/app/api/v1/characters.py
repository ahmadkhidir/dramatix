"""Character API endpoints — CRUD for character profiles and reference images.

Routes:
  POST   /api/v1/characters                    — create new character
  GET    /api/v1/characters                    — list characters (by story or cast library)
  GET    /api/v1/characters/{id}               — get character by ID
  PATCH  /api/v1/characters/{id}               — update character
  DELETE /api/v1/characters/{id}               — delete character
  POST   /api/v1/characters/{id}/refs          — add reference image by URL
  POST   /api/v1/characters/{id}/refs/upload   — upload reference image file
  DELETE /api/v1/characters/{id}/refs/{r_id}   — remove reference image
  POST   /api/v1/characters/{id}/generate-ref  — auto-generate reference image
  POST   /api/v1/characters/auto-generate      — AI-generate characters from story premise
"""

import uuid
from datetime import datetime
from typing import Optional

from fastapi import (
    APIRouter,
    Depends,
    File,
    HTTPException,
    Query,
    UploadFile,
    status,
)
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.gemini_adapter import GeminiAdapter
from app.database import get_db
from app.dependencies.auth import get_current_user
from app.models.user import User
from app.services.character_service import CharacterService
from app.services.storage import StorageError, build_ref_public_url
from app.services.story_service import StoryService

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class CharacterCreateRequest(BaseModel):
    """Fields for creating a new character."""

    name: str = Field(max_length=100, description="Character name")
    story_id: Optional[uuid.UUID] = Field(
        default=None, description="Story to cast this character in"
    )
    role: Optional[str] = Field(default=None, max_length=50)
    visual_attributes: Optional[dict] = Field(default=None)
    voice_attributes: Optional[dict] = Field(default=None)
    personality_traits: Optional[list] = Field(default=None)
    speech_patterns: Optional[dict] = Field(default=None)
    relationships: Optional[list] = Field(default=None)
    is_cast_member: bool = Field(
        default=False, description="Save to reusable cast library"
    )


class CharacterUpdateRequest(BaseModel):
    """Fields for updating a character. Only provided fields are changed."""

    name: Optional[str] = Field(default=None, max_length=100)
    role: Optional[str] = Field(default=None, max_length=50)
    visual_attributes: Optional[dict] = None
    voice_attributes: Optional[dict] = None
    personality_traits: Optional[list] = None
    speech_patterns: Optional[dict] = None
    relationships: Optional[list] = None
    is_cast_member: Optional[bool] = None


class CharacterRefResponse(BaseModel):
    """Public reference image representation."""

    ref_id: uuid.UUID
    character_id: uuid.UUID
    image_url: str
    image_type: str
    generated_by: str
    created_at: datetime


class CharacterResponse(BaseModel):
    """Public character representation."""

    character_id: uuid.UUID
    user_id: uuid.UUID
    story_id: Optional[uuid.UUID] = None
    name: str
    role: Optional[str] = None
    visual_attributes: dict = Field(default_factory=dict)
    voice_attributes: dict = Field(default_factory=dict)
    personality_traits: list = Field(default_factory=list)
    speech_patterns: dict = Field(default_factory=dict)
    relationships: list = Field(default_factory=list)
    is_cast_member: bool = False
    created_at: datetime
    updated_at: datetime
    reference_images: list[CharacterRefResponse] = Field(default_factory=list)

    @classmethod
    def from_orm(cls, character, refs: list) -> "CharacterResponse":
        """Build response from a Character ORM object and its refs."""
        return cls(
            character_id=character.character_id,
            user_id=character.user_id,
            story_id=character.story_id,
            name=character.name,
            role=character.role,
            visual_attributes=character.visual_attributes,
            voice_attributes=character.voice_attributes,
            personality_traits=character.personality_traits,
            speech_patterns=character.speech_patterns,
            relationships=character.relationships,
            is_cast_member=character.is_cast_member,
            created_at=character.created_at,
            updated_at=character.updated_at,
            reference_images=[
                CharacterRefResponse(
                    ref_id=r.ref_id,
                    character_id=r.character_id,
                    image_url=build_ref_public_url(r.image_url) or r.image_url,
                    image_type=r.image_type,
                    generated_by=r.generated_by,
                    created_at=r.created_at,
                )
                for r in refs
            ],
        )


class CharacterListResponse(BaseModel):
    """Paginated list of characters."""

    items: list[CharacterResponse]
    total: int
    limit: int
    offset: int


class DeleteCharacterResponse(BaseModel):
    """Confirmation of character deletion."""

    message: str
    character_id: uuid.UUID


class AddRefRequest(BaseModel):
    """Fields for adding a reference image."""

    image_url: str = Field(max_length=500, description="URL to the reference image")
    image_type: str = Field(default="portrait", max_length=20)
    generated_by: str = Field(default="user_uploaded", max_length=20)


class DeleteRefResponse(BaseModel):
    """Confirmation of reference image removal."""

    message: str
    ref_id: uuid.UUID


# ---------------------------------------------------------------------------
# Auto-Generate Characters
# ---------------------------------------------------------------------------


class GenerateCharactersRequest(BaseModel):
    """Request to AI-generate characters from a story premise."""

    story_id: uuid.UUID = Field(description="Story to cast generated characters into")
    count: int = Field(
        default=2,
        ge=1,
        le=4,
        description="Number of characters to generate (1-4). Defaults to 2.",
    )


class GenerateCharactersResponse(BaseModel):
    """Response containing AI-generated characters."""

    items: list[CharacterResponse]
    total: int


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


async def _get_or_create_user_id(token: dict, db: AsyncSession) -> uuid.UUID:
    """Get the user's internal UUID, creating the User row if needed.

    Mirrors the logic from users.py to ensure the user record exists
    before any character operations that reference the user FK.
    """
    firebase_uid = token["uid"]
    email = token.get("email", "")
    name = token.get("name", "")

    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    user_id = uuid.uuid5(namespace, firebase_uid)

    # Check if user already exists
    from sqlalchemy import select as sa_select
    result = await db.execute(
        sa_select(User).where(User.firebase_uid == firebase_uid)
    )
    user = result.scalars().first()

    if user is None:
        user = User(
            user_id=user_id,
            firebase_uid=firebase_uid,
            email=email,
            display_name=name or email.split("@")[0],
        )
        db.add(user)
        await db.commit()
        await db.refresh(user)

    return user_id


async def _build_character_response(
    service: CharacterService, character
) -> CharacterResponse:
    """Build a full CharacterResponse with reference images."""
    refs = await service.list_refs(character.character_id)
    return CharacterResponse.from_orm(character, refs)


def _build_ref_response(ref) -> CharacterRefResponse:
    """Build a CharacterRefResponse with a resolved public URL."""
    return CharacterRefResponse(
        ref_id=ref.ref_id,
        character_id=ref.character_id,
        image_url=build_ref_public_url(ref.image_url) or ref.image_url,
        image_type=ref.image_type,
        generated_by=ref.generated_by,
        created_at=ref.created_at,
    )


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


@router.post(
    "/characters",
    response_model=CharacterResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a new character",
)
async def create_character(
    body: CharacterCreateRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Create a new character profile. Optionally cast into a story."""
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    try:
        character = await service.create(
            user_id=user_id,
            name=body.name,
            story_id=body.story_id,
            role=body.role,
            visual_attributes=body.visual_attributes,
            voice_attributes=body.voice_attributes,
            personality_traits=body.personality_traits,
            speech_patterns=body.speech_patterns,
            relationships=body.relationships,
            is_cast_member=body.is_cast_member,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return await _build_character_response(service, character)


@router.get(
    "/characters",
    response_model=CharacterListResponse,
    summary="List characters",
)
async def list_characters(
    story_id: Optional[uuid.UUID] = Query(
        default=None, description="Filter by story"
    ),
    cast_library: bool = Query(
        default=False, description="List cast library characters"
    ),
    search: Optional[str] = Query(default=None, description="Search in name"),
    sort_by: str = Query(default="updated_at"),
    sort_desc: bool = Query(default=True),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """List characters: by story, cast library, or both.

    - Pass `story_id` to list characters for a specific story.
    - Pass `cast_library=true` to list saved cast library characters.
    - If neither is set, returns all characters for the user.
    """
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    if story_id is not None:
        characters = await service.list_by_story(story_id, user_id=user_id)
        total = len(characters)
    elif cast_library:
        characters, total = await service.list_cast_library(
            user_id=user_id,
            search=search,
            sort_by=sort_by,
            sort_desc=sort_desc,
            limit=limit,
            offset=offset,
        )
    else:
        # List all characters for the user (both story-bound and cast library).
        # We'll use cast_library mode for now; unbiased listing via a combined
        # query will be added when needed.
        characters, total = await service.list_cast_library(
            user_id=user_id,
            search=search,
            sort_by=sort_by,
            sort_desc=sort_desc,
            limit=limit,
            offset=offset,
        )

    items = [
        await _build_character_response(service, c) for c in characters
    ]
    return CharacterListResponse(
        items=items,
        total=total,
        limit=limit,
        offset=offset,
    )


@router.get(
    "/characters/{character_id}",
    response_model=CharacterResponse,
    summary="Get character by ID",
)
async def get_character(
    character_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Get a single character by ID with all reference images."""
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    character = await service.get_by_id(character_id, user_id=user_id)
    if character is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )
    return await _build_character_response(service, character)


@router.patch(
    "/characters/{character_id}",
    response_model=CharacterResponse,
    summary="Update character",
)
async def update_character(
    character_id: uuid.UUID,
    body: CharacterUpdateRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Update a character's fields. Only provided fields are changed."""
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    update_fields = body.model_dump(exclude_unset=True)
    if not update_fields:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No fields to update",
        )

    character = await service.update(
        character_id, user_id=user_id, **update_fields
    )
    if character is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )
    return await _build_character_response(service, character)


@router.delete(
    "/characters/{character_id}",
    response_model=DeleteCharacterResponse,
    summary="Delete character",
)
async def delete_character(
    character_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Delete a character and all associated reference images."""
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    deleted = await service.delete(character_id, user_id=user_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )
    return DeleteCharacterResponse(
        message="Character deleted successfully",
        character_id=character_id,
    )


# ---------------------------------------------------------------------------
# Reference Image Endpoints
# ---------------------------------------------------------------------------


@router.post(
    "/characters/{character_id}/refs",
    response_model=CharacterRefResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Add reference image by URL",
)
async def add_reference_image(
    character_id: uuid.UUID,
    body: AddRefRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Add a reference image by URL for a character.

    Max 1 reference image per character. Accepts an image URL directly.
    For file uploads, use POST /characters/{id}/refs/upload.

    Image types: portrait, full_body, expression_sheet, action_pose.
    Generated by: user_uploaded, system_generated.
    """
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    # Verify character exists and is owned by the user
    character = await service.get_by_id(character_id, user_id=user_id)
    if character is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )

    try:
        ref = await service.add_reference_image(
            character_id=character_id,
            image_url=body.image_url,
            image_type=body.image_type,
            generated_by=body.generated_by,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    return _build_ref_response(ref)


@router.post(
    "/characters/{character_id}/refs/upload",
    response_model=CharacterRefResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Upload reference image file",
)
async def upload_reference_image(
    character_id: uuid.UUID,
    file: UploadFile = File(..., description="Image file (PNG, JPG, WEBP)"),
    image_type: str = Query(default="portrait"),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Upload a reference image file for a character.

    Accepts multipart form data with the image file. The file is uploaded
    to R2/MinIO storage and a CharacterRef record is created.

    Max 1 reference image per character.
    Allowed formats: PNG, JPG, JPEG, WEBP (max 10 MB).
    """
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    # Verify character exists and is owned by the user
    character = await service.get_by_id(character_id, user_id=user_id)
    if character is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )

    # Read file contents
    file_data = await file.read()
    if not file_data:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty.",
        )

    filename = file.filename or "image.png"

    try:
        ref = await service.upload_ref_image(
            character_id=character_id,
            file_data=file_data,
            filename=filename,
            image_type=image_type,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )
    except StorageError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Storage error: {e}",
        )

    return _build_ref_response(ref)


@router.delete(
    "/characters/{character_id}/refs/{ref_id}",
    response_model=DeleteRefResponse,
    summary="Remove reference image",
)
async def remove_reference_image(
    character_id: uuid.UUID,
    ref_id: uuid.UUID,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Remove a reference image from a character."""
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    # Verify character exists and is owned by the user
    character = await service.get_by_id(character_id, user_id=user_id)
    if character is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )

    deleted = await service.remove_reference_image(ref_id, character_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reference image not found",
        )
    return DeleteRefResponse(
        message="Reference image removed",
        ref_id=ref_id,
    )


@router.post(
    "/characters/{character_id}/generate-ref",
    response_model=CharacterRefResponse,
    status_code=status.HTTP_202_ACCEPTED,
    summary="Auto-generate reference image",
)
async def generate_reference_image(
    character_id: uuid.UUID,
    image_type: str = Query(default="portrait"),
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Auto-generate a reference image using AI and upload to storage.

    Builds an image generation prompt from the character's visual
    attributes, calls the Gemini image model, uploads the result to
    R2/MinIO, and creates a CharacterRef record.

    Max 1 reference image per character.
    """
    user_id = await _get_or_create_user_id(token, db)
    service = CharacterService(db)

    # Verify character exists and is owned by the user
    character = await service.get_by_id(character_id, user_id=user_id)
    if character is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Character not found",
        )

    try:
        ref = await service.generate_ref_image(
            character_id=character_id,
            image_type=image_type,
            image_adapter=GeminiAdapter(),
        )
    except NotImplementedError as e:
        raise HTTPException(
            status_code=status.HTTP_501_NOT_IMPLEMENTED,
            detail=str(e),
        )
    except RuntimeError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"AI generation error: {e}",
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )
    except StorageError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Storage error: {e}",
        )

    return _build_ref_response(ref)


# ---------------------------------------------------------------------------
# Auto-Generate Characters from Story Premise
# ---------------------------------------------------------------------------


@router.post(
    "/characters/auto-generate",
    response_model=GenerateCharactersResponse,
    status_code=status.HTTP_201_CREATED,
    summary="AI-generate characters from story premise",
)
async def auto_generate_characters(
    body: GenerateCharactersRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Generate characters automatically from the story premise using AI.

    Uses a text generation adapter (Gemini) to analyze the story premise
    and create a cast of characters with names, visual descriptions,
    voice profiles, and personality traits.

    Limits: 1-4 characters per generation, max 4 per story (MVP).
    """
    user_id = await _get_or_create_user_id(token, db)

    # Verify story exists and is owned by the user
    story_service = StoryService(db)
    story = await story_service.get_by_id(body.story_id, user_id=user_id)
    if story is None:
        # Check if story exists at all (distinguish 404 vs 403)
        story_no_scope = await story_service.get_by_id(body.story_id)
        if story_no_scope is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Story not found",
            )
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You do not own this story",
        )

    service = CharacterService(db)
    try:
        characters = await service.generate_characters(
            story_id=body.story_id,
            user_id=user_id,
            premise=story.premise or "",
            genre=story.genre,
            count=body.count,
            text_adapter=GeminiAdapter(),
        )
    except RuntimeError as e:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"AI provider error: {e}",
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    items = [
        await _build_character_response(service, c) for c in characters
    ]
    return GenerateCharactersResponse(
        items=items,
        total=len(items),
    )
