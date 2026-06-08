"""Celery tasks for async generation processing (local development).

In production, SQS-triggered Lambda replaces this. Celery provides
a local equivalent for development using Redis as the broker.

Tasks:
- process_stage1: Processes Stage 1 image generation for a segment.
"""

import asyncio
import uuid

from app.database import _get_sessionmaker
from app.services.generation_service import GenerationService
from app.worker.celery_app import celery_app

# ---------------------------------------------------------------------------
# Retry settings
# ---------------------------------------------------------------------------

MAX_RETRIES = 3
RETRY_BASE_DELAY_SEC = 2  # exponential backoff: 2s, 4s, 8s


# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------


async def _run_stage1(
    segment_id_str: str,
    attempt: int,
) -> dict:
    """Run Stage 1 generation for a segment inside an async session.

    Args:
        segment_id_str: The segment UUID as a string.
        attempt: Current attempt number.

    Returns:
        A dict with success, image_url, thumbnail_url, error keys.
    """
    segment_id = uuid.UUID(segment_id_str)
    sessionmaker = _get_sessionmaker()

    async with sessionmaker() as session:
        service = GenerationService(session)
        try:
            scene_image = await service.process_stage1(
                segment_id,
                attempt=attempt,
            )

            if scene_image is not None:
                return {
                    "success": True,
                    "image_url": scene_image.image_url,
                    "thumbnail_url": scene_image.thumbnail_url,
                    "image_id": str(scene_image.image_id),
                }
            else:
                return {
                    "success": False,
                    "error": "Stage 1 generation returned no result",
                }
        except Exception as exc:
            return {
                "success": False,
                "error": str(exc),
            }


# ---------------------------------------------------------------------------
# Tasks
# ---------------------------------------------------------------------------


@celery_app.task(
    bind=True,
    max_retries=MAX_RETRIES,
    default_retry_delay=RETRY_BASE_DELAY_SEC,
    autoretry_for=(Exception,),
)
def process_stage1(self, segment_id: str) -> dict:
    """Celery task: process Stage 1 image generation for a segment.

    Called when a generation job is enqueued for Stage 1. Handles
    retries with exponential backoff via Celery's built-in retry.

    Args:
        segment_id: The segment UUID as a string.

    Returns:
        A dict with generation result details.
    """
    attempt = self.request.retries

    try:
        # Run the async generation in the event loop
        loop = asyncio.get_event_loop()
        if loop.is_running():
            # In a running loop (e.g., eventlet/gevent executor),
            # we schedule the coroutine.
            future = asyncio.run_coroutine_threadsafe(
                _run_stage1(segment_id, attempt), loop
            )
            result = future.result(timeout=120)
        else:
            result = loop.run_until_complete(_run_stage1(segment_id, attempt))

        if not result.get("success"):
            # Retry with Celery's exponential backoff
            retry_delay = RETRY_BASE_DELAY_SEC * (2 ** attempt)
            raise self.retry(countdown=retry_delay)

        return result

    except self.MaxRetriesExceededError:
        return {
            "success": False,
            "error": f"Max retries ({MAX_RETRIES}) exceeded for segment {segment_id}",
            "segment_id": segment_id,
        }
