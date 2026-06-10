"""FastAPI application factory with Mangum adapter for AWS Lambda.

Creates a FastAPI app with versioned API routes, CORS middleware,
database connection lifecycle, and a Mangum handler for Lambda deployment.
"""

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from mangum import Mangum

from app.api.v1.ai_generate import router as ai_generate_router
from app.api.v1.characters import router as characters_router
from app.api.v1.dashboard import router as dashboard_router
from app.api.v1.generation import router as generation_router
from app.api.v1.health import router as health_router
from app.api.v1.prompts import router as prompts_router
from app.api.v1.relationships import router as relationships_router
from app.api.v1.scenes import router as scenes_router
from app.api.v1.stories import router as stories_router
from app.api.v1.users import router as users_router
from app.api.v1.ws import router as ws_router
from app.config import settings
from app.database import create_tables, dispose_engine


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan — initialize DB pool on startup, clean up on shutdown."""
    await create_tables()
    yield
    await dispose_engine()


def create_app() -> FastAPI:
    """Create and configure the FastAPI application.

    Returns:
        FastAPI: Configured application instance.
    """
    app = FastAPI(
        title=settings.app_name,
        version=settings.app_version,
        docs_url="/docs" if settings.debug else None,
        redoc_url="/redoc" if settings.debug else None,
        openapi_url="/openapi.json",
        lifespan=lifespan,
    )

    # CORS middleware
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # Register API routers
    app.include_router(health_router, prefix="/api/v1", tags=["health"])
    app.include_router(users_router, prefix="/api/v1", tags=["users"])
    app.include_router(stories_router, prefix="/api/v1", tags=["stories"])
    app.include_router(characters_router, prefix="/api/v1", tags=["characters"])
    app.include_router(dashboard_router, prefix="/api/v1", tags=["dashboard"])
    app.include_router(scenes_router, prefix="/api/v1", tags=["scenes"])
    app.include_router(relationships_router, prefix="/api/v1", tags=["relationships"])
    app.include_router(prompts_router, prefix="/api/v1", tags=["prompts"])
    app.include_router(generation_router, prefix="/api/v1", tags=["generation"])

    # AI batch generation (no prefix — paths are fully specified as /api/v1/stories/ai-generate)
    app.include_router(ai_generate_router, tags=["ai_generate"])

    # WebSocket router (no API prefix — direct at /ws)
    app.include_router(ws_router, tags=["websocket"])

    return app


# Application instance
app = create_app()

# Mangum handler for AWS Lambda
handler = Mangum(app, lifespan="off")
