"""Firebase Auth JWT validation and FastAPI dependency.

This module provides:
- Firebase token verification
- get_current_user dependency for route handlers
- Optional auth (get_optional_user) for public routes that need user context

JWT validation uses the Firebase Admin SDK. In local development,
a mock mode is available when Firebase credentials are not configured.
"""

import os
from typing import Optional
from uuid import UUID

import firebase_admin
from firebase_admin import auth as firebase_auth
from firebase_admin import credentials
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.config import settings

# ---------------------------------------------------------------------------
# Firebase Admin SDK initialization
# ---------------------------------------------------------------------------

_firebase_app: Optional[firebase_admin.App] = None


def _get_firebase_app() -> Optional[firebase_admin.App]:
    """Get or initialize the Firebase Admin SDK app.

    Returns:
        The Firebase app instance, or None if mock mode is enabled
        or credentials are missing.
    """
    global _firebase_app
    if _firebase_app is not None:
        return _firebase_app

    # Mock mode: bypass Firebase entirely in local development
    if settings.mock_auth:
        return None

    cred_path = settings.firebase_credentials_json
    if cred_path and os.path.isfile(cred_path):
        try:
            cred = credentials.Certificate(cred_path)
            _firebase_app = firebase_admin.initialize_app(cred)
            return _firebase_app
        except Exception:
            return None

    if settings.firebase_project_id:
        try:
            cred = credentials.ApplicationDefault()
            _firebase_app = firebase_admin.initialize_app(
                cred, {"project_id": settings.firebase_project_id}
            )
            return _firebase_app
        except Exception:
            return None

    return None


# ---------------------------------------------------------------------------
# Security scheme
# ---------------------------------------------------------------------------

bearer_scheme = HTTPBearer(auto_error=False)


async def verify_firebase_token(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
) -> dict:
    """Verify a Firebase Auth JWT and return the decoded token.

    Args:
        credentials: Bearer token from Authorization header.

    Returns:
        Decoded Firebase token dict containing uid, email, etc.

    Raises:
        HTTPException 401: If the token is missing or invalid.
    """
    if credentials is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing authorization credentials",
        )

    token = credentials.credentials
    firebase_app = _get_firebase_app()

    if firebase_app is None:
        # Mock mode for local development without Firebase
        return _mock_verify_token(token)

    try:
        decoded = firebase_auth.verify_id_token(token, app=firebase_app)
        return decoded
    except firebase_auth.InvalidIdTokenError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication token",
        )
    except firebase_auth.ExpiredIdTokenError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token has expired",
        )
    except firebase_auth.RevokedIdTokenError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token has been revoked",
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Authentication failed: {str(e)}",
        )


def _mock_verify_token(token: str) -> dict:
    """Mock token verification for local development.

    When Firebase credentials are not configured, accept any token
    and return a fake user. This enables development without Firebase.

    Args:
        token: Any string (ignored in mock mode).

    Returns:
        A mock Firebase token dict.
    """
    return {
        "uid": "mock-user-001",
        "email": "director@dramatix.local",
        "name": "Test Director",
        "picture": "",
        "email_verified": True,
    }


async def verify_optional_token(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
) -> Optional[dict]:
    """Verify a Firebase token if present, return None if missing.

    For public endpoints that optionally use user context.

    Args:
        credentials: Bearer token (may be None).

    Returns:
        Decoded token dict or None.
    """
    if credentials is None:
        return None
    try:
        return await verify_firebase_token(credentials)
    except HTTPException:
        return None
