"""Celery app for local development.

In production, SQS-triggered Lambda replaces this.
Celery provides a local equivalent for development.
"""

from celery import Celery

from app.config import settings

celery_app = Celery(
    "dramatix",
    broker=settings.redis_url,
    backend=settings.redis_url,
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    task_track_started=True,
    task_acks_late=True,
    worker_prefetch_multiplier=1,
)

# Auto-discover tasks in the worker package
celery_app.autodiscover_tasks(["app.worker"])
