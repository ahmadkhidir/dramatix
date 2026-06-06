"""FastAPI dependency injection — auth, database session.

Dependencies are injected into route handlers via FastAPI's Depends().
"""

from typing import Optional

from fastapi import Depends

from app.database import get_db  # noqa: F401 — re-export
from app.middleware.auth import verify_firebase_token, verify_optional_token


async def get_current_user(
    token: dict = Depends(verify_firebase_token),
) -> dict:
    """Get the currently authenticated user from a verified Firebase JWT.

    Args:
        token: Verified Firebase token dict.

    Returns:
        Decoded Firebase token with uid, email, name, etc.
    """
    return token


async def get_optional_user(
    token: Optional[dict] = Depends(verify_optional_token),
) -> Optional[dict]:
    """Get the current user if authenticated, None otherwise."""
    return token


async def get_current_user_id(
    token: dict = Depends(verify_firebase_token),
) -> str:
    """Extract the Firebase UID from a verified token."""
    return token["uid"]
