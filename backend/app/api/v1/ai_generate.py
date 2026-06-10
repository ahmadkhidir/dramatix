"""AI batch story generation endpoint — free-form text to structured story.

Routes:
  POST /api/v1/stories/ai-generate — parse free-form text into story structure

The AI parses the input into a complete story with characters, relationships,
scenes, and dialogue — all created in a single transaction. No media is
generated (character images, scene images, videos). The user reviews the
structure and triggers media generation per scene manually.
"""

import uuid

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlmodel.ext.asyncio.session import AsyncSession

from app.adapters.gemini_adapter import GeminiAdapter
from app.database import get_db
from app.dependencies.auth import get_current_user
from app.models.user import User
from app.services.story_parser_service import StoryParserService

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class AIGenerateRequest(BaseModel):
    """Free-form story text to parse into structured data."""

    text: str = Field(
        min_length=10,
        max_length=50000,
        description="Free-form story description from the user",
    )


class _CharacterItem(BaseModel):
    """A character in the generated story response."""

    character_id: uuid.UUID
    name: str
    role: str | None
    visual_description: str
    voice_description: str
    personality_traits: list[str]


class _RelationshipItem(BaseModel):
    """A relationship in the generated story response."""

    relationship_id: uuid.UUID
    from_character_id: uuid.UUID
    to_character_id: uuid.UUID
    description: str


class _DialogueLine(BaseModel):
    """A single line of dialogue in a scene."""

    speaker_id: str
    line_text: str
    emotion: str


class _SceneItem(BaseModel):
    """A scene in the generated story response."""

    scene_id: uuid.UUID
    index: int
    title: str | None
    setting_description: str
    mood: str | None
    characters_present: list[str]  # UUID strings
    dialogue: list[_DialogueLine]
    estimated_duration_sec: int | None


class AIGenerateResponse(BaseModel):
    """Result of an AI batch story generation."""

    story_id: uuid.UUID
    title: str
    premise: str
    genre: str | None
    audience: str | None
    characters: list[_CharacterItem]
    relationships: list[_RelationshipItem]
    scenes: list[_SceneItem]

    class Config:
        from_attributes = True


# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------


@router.post(
    "/api/v1/stories/ai-generate",
    response_model=AIGenerateResponse,
    status_code=status.HTTP_201_CREATED,
    summary="AI generate a complete story structure from free-form text",
)
async def ai_generate_story(
    request: AIGenerateRequest,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    """Generate a complete story structure from free-form text.

    The AI parses the user's natural language description into a structured
    story with:
    - Story metadata (title, premise, genre, audience)
    - Character profiles (name, role, visual, voice, personality)
    - Character relationships (directional dynamics)
    - Scenes with dialogue (speaker, text, emotion)

    No media (images, videos) is generated. The user reviews the structure
    on the AI-Generated Story Review screen and then triggers media
    generation per scene in Scene Studio.

    The story is created in 'draft' status.
    """
    # Build the text adapter
    try:
        text_adapter = GeminiAdapter()
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"AI provider unavailable: {e}",
        )

    # Parse and create
    parser = StoryParserService(db)
    try:
        result = await parser.parse_and_create(
            user_id=current_user.user_id,
            text=request.text,
            text_adapter=text_adapter,
        )
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e),
        )

    # Build response
    story = result.story
    if story is None:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Story generation failed to create a story.",
        )

    return AIGenerateResponse(
        story_id=story.story_id,
        title=story.title,
        premise=story.premise,
        genre=story.genre,
        audience=story.audience,
        characters=[
            _CharacterItem(
                character_id=c.character_id,
                name=c.name,
                role=c.role,
                visual_description=c.visual_description or "",
                voice_description=c.voice_description or "",
                personality_traits=c.personality_traits,
            )
            for c in result.characters
        ],
        relationships=[
            _RelationshipItem(
                relationship_id=r.relationship_id,
                from_character_id=r.from_character_id,
                to_character_id=r.to_character_id,
                description=r.description,
            )
            for r in result.relationships
        ],
        scenes=[
            _SceneItem(
                scene_id=s.scene_id,
                index=s.index,
                title=s.title,
                setting_description=s.setting_description or "",
                mood=s.mood,
                characters_present=s.characters_present,
                dialogue=[
                    _DialogueLine(
                        speaker_id=line.get("speaker_id", ""),
                        line_text=line.get("line_text", ""),
                        emotion=line.get("emotion", "neutral"),
                    )
                    for line in s.dialogue_script
                ],
                estimated_duration_sec=s.estimated_duration_sec,
            )
            for s in result.scenes
        ],
    )
