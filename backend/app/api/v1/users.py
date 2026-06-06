"""User API endpoints — profile management for authenticated users.

All routes require a valid Firebase JWT.
Routes:
  GET    /api/v1/users/me      — get current user profile
  PATCH  /api/v1/users/me      — update current user profile
  DELETE /api/v1/users/me      — delete current user account

Uses PostgreSQL for persistence via the User model.
"""

import uuid
from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm.attributes import flag_modified
from sqlmodel.ext.asyncio.session import AsyncSession

from app.database import get_db
from app.dependencies.auth import get_current_user
from app.models.user import User

router = APIRouter()


# ---------------------------------------------------------------------------
# Request / Response schemas
# ---------------------------------------------------------------------------


class UserProfileResponse(BaseModel):
    """Public user profile returned by the API."""

    user_id: uuid.UUID
    email: str
    display_name: str
    avatar_url: Optional[str] = None
    preferences: dict = Field(default_factory=dict)
    created_at: datetime
    updated_at: datetime


class UpdateProfileRequest(BaseModel):
    """Fields allowed for profile updates."""

    display_name: Optional[str] = Field(
        default=None, max_length=100, description="Public display name"
    )
    preferences: Optional[dict] = Field(
        default=None, description="Partial or full preferences object to merge"
    )


class DeleteAccountResponse(BaseModel):
    """Confirmation of account deletion."""

    message: str
    deleted_user_id: uuid.UUID


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _derive_user_id(token: dict) -> uuid.UUID:
    """Derive a stable internal UUID from the Firebase UID.

    Uses UUIDv5 with a fixed namespace so the same Firebase user
    always maps to the same internal UUID.
    """
    namespace = uuid.UUID("6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    return uuid.uuid5(namespace, token["uid"])


async def _get_or_create_user(
    db: AsyncSession, token: dict
) -> User:
    """Get the User record for a Firebase token, creating it if needed.

    Args:
        db: Database session.
        token: Verified Firebase token dict.

    Returns:
        The User object (existing or newly created).
    """
    firebase_uid = token["uid"]
    email = token.get("email", "")
    name = token.get("name", "")

    # Look up by firebase_uid
    result = await db.execute(
        select(User).where(User.firebase_uid == firebase_uid)
    )
    user = result.scalars().first()

    if user is None:
        user = User(
            user_id=_derive_user_id(token),
            firebase_uid=firebase_uid,
            email=email,
            display_name=name or email.split("@")[0],
        )
        db.add(user)
        await db.commit()
        await db.refresh(user)

    return user


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


@router.get(
    "/users/me",
    response_model=UserProfileResponse,
    summary="Get current user profile",
)
async def get_my_profile(
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Return the authenticated user's profile.

    Creates the user record on first call if it doesn't exist.
    """
    user = await _get_or_create_user(db, token)
    return UserProfileResponse(
        user_id=user.user_id,
        email=user.email,
        display_name=user.display_name,
        avatar_url=user.avatar_url,
        preferences=user.preferences,
        created_at=user.created_at,
        updated_at=user.updated_at,
    )


@router.patch(
    "/users/me",
    response_model=UserProfileResponse,
    summary="Update current user profile",
)
async def update_my_profile(
    body: UpdateProfileRequest,
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Update the authenticated user's display name and/or preferences."""
    user = await _get_or_create_user(db, token)

    if body.display_name is not None:
        user.display_name = body.display_name

    if body.preferences is not None:
        user.preferences = {**user.preferences, **body.preferences}
        # JSON columns need explicit dirty-flag for SQLAlchemy change tracking.
        flag_modified(user, "preferences")

    user.updated_at = datetime.now(timezone.utc)
    await db.commit()
    await db.refresh(user)

    return UserProfileResponse(
        user_id=user.user_id,
        email=user.email,
        display_name=user.display_name,
        avatar_url=user.avatar_url,
        preferences=user.preferences,
        created_at=user.created_at,
        updated_at=user.updated_at,
    )


@router.delete(
    "/users/me",
    response_model=DeleteAccountResponse,
    summary="Delete current user account",
)
async def delete_my_account(
    token: dict = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Permanently delete the authenticated user's account.

    In future slices, cascades to stories, characters, and assets.
    """
    user = await _get_or_create_user(db, token)

    deleted_id = user.user_id
    await db.delete(user)
    await db.commit()

    return DeleteAccountResponse(
        message="Account deleted successfully",
        deleted_user_id=deleted_id,
    )
