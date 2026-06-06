"""Health check endpoint for monitoring and load balancer probes."""

from fastapi import APIRouter

from app.config import settings

router = APIRouter()


@router.get("/health")
async def health_check() -> dict:
    """Return application health status.

    Returns:
        dict: Health status with app name, version, and environment.
    """
    return {
        "status": "ok",
        "app": settings.app_name,
        "version": settings.app_version,
        "environment": settings.environment,
    }
