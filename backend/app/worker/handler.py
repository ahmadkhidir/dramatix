"""AWS Lambda handler for SQS-triggered generation jobs.

Processes generation jobs from the SQS queue, calling the
GenerationService for each message. Handles retry logic and
batch failure reporting.

For local development, Celery tasks in tasks.py replace this.
In production, this Lambda is triggered by the SQS generation queue.

Message format (from SQS queue):
    {
        "segment_id": "uuid-string",
        "story_id": "uuid-string",
        "stage": "stage1",
        "attempt": 0
    }

See docs/Dramatix/architecture.md#infrastructure for the full infra design.
"""

import asyncio
import json
import uuid
from typing import Any

from app.database import _get_sessionmaker
from app.services.generation_service import GenerationService

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

MAX_RETRIES = 3


# ---------------------------------------------------------------------------
# Handler
# ---------------------------------------------------------------------------


def handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    """SQS-triggered Lambda handler for generation jobs.

    Processes a batch of SQS messages, each representing a generation
    job for a single segment/stage. Failed messages are returned in
    batchItemFailures for SQS to retry or DLQ.

    Args:
        event: SQS event containing Records with generation job messages.
        context: Lambda execution context.

    Returns:
        A dict with batchItemFailures listing message IDs that failed
        and should be returned to the queue.
    """
    records = event.get("Records", [])
    if not records:
        return {"batchItemFailures": []}

    # Process all records in the batch
    results = asyncio.run(_process_batch(records))

    # Collect failed message IDs
    batch_item_failures = [
        {"itemIdentifier": msg_id} for msg_id in results["failed_message_ids"]
    ]

    return {"batchItemFailures": batch_item_failures}


# ---------------------------------------------------------------------------
# Internal — batch processing
# ---------------------------------------------------------------------------


async def _process_batch(records: list[dict]) -> dict:
    """Process a batch of SQS records concurrently.

    Each record is processed independently. Failures are collected
    and reported back to SQS.

    Args:
        records: List of SQS record dicts.

    Returns:
        Dict with failed_message_ids list.
    """
    tasks = [_process_record(rec) for rec in records]
    results = await asyncio.gather(*tasks, return_exceptions=True)

    failed_ids = []
    for rec, result in zip(records, results):
        message_id = rec.get("messageId", "unknown")
        if isinstance(result, Exception) or (
            isinstance(result, dict) and not result.get("success", True)
        ):
            failed_ids.append(message_id)

    return {"failed_message_ids": failed_ids}


async def _process_record(record: dict) -> dict:
    """Process a single SQS record.

    Parses the message body, creates a GenerationService, and
    processes the Stage 1 job.

    Args:
        record: An SQS record dict with body, messageId, etc.

    Returns:
        A dict with success boolean and optional error/details.
    """
    try:
        body = json.loads(record.get("body", "{}"))
    except json.JSONDecodeError as exc:
        return {
            "success": False,
            "error": f"Invalid JSON in message body: {exc}",
        }

    segment_id_str = body.get("segment_id")
    stage = body.get("stage", "stage1")
    attempt = body.get("attempt", 0)

    if not segment_id_str:
        return {
            "success": False,
            "error": "Missing segment_id in message body",
        }

    try:
        segment_id = uuid.UUID(str(segment_id_str))
    except (ValueError, AttributeError) as exc:
        return {
            "success": False,
            "error": f"Invalid segment_id UUID: {exc}",
        }

    # Process the generation job
    sessionmaker = _get_sessionmaker()
    async with sessionmaker() as session:
        service = GenerationService(session)

        if stage == "stage1":
            scene_image = await service.process_stage1(
                segment_id,
                attempt=attempt,
            )
            if scene_image is not None:
                return {
                    "success": True,
                    "image_id": str(scene_image.image_id),
                    "image_url": scene_image.image_url,
                }
            else:
                return {
                    "success": False,
                    "error": "Stage 1 generation returned no result",
                }

    return {
        "success": False,
        "error": f"Unknown stage: {stage}",
    }
