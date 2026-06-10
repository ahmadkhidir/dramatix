"""Storage service — upload/download files to R2/MinIO (S3-compatible).

Provides an async-safe wrapper around boto3 for object storage operations.
In production, R2 has zero egress fees; in local dev, MinIO mimics the S3 API.

Usage:
    storage = StorageService()
    url = await storage.upload_cover_image(story_id, file_content, extension)
"""

import uuid
from io import BytesIO
from typing import Optional

import boto3
from botocore.config import Config as BotoConfig
from botocore.exceptions import BotoCoreError, ClientError

from app.config import settings

# ---------------------------------------------------------------------------
# Allowed extensions and MIME types
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Shared constants for all upload types
# ---------------------------------------------------------------------------

ALLOWED_COVER_EXTENSIONS: set[str] = {".png", ".jpg", ".jpeg", ".webp"}
ALLOWED_COVER_MIME_TYPES: dict[str, str] = {
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".webp": "image/webp",
}
MAX_COVER_SIZE_BYTES: int = 10 * 1024 * 1024  # 10 MB

ALLOWED_REF_EXTENSIONS: set[str] = {".png", ".jpg", ".jpeg", ".webp"}
ALLOWED_REF_MIME_TYPES: dict[str, str] = {
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".webp": "image/webp",
}
MAX_REF_SIZE_BYTES: int = 10 * 1024 * 1024  # 10 MB


def build_cover_public_url(value: str | None) -> str | None:
    """Construct a full public URL from a stored value and current config.

    The database stores an object key (e.g. "covers/<uuid>.png") for new
    records. Legacy records may still contain absolute URLs. This function
    handles both cases:

    - Object key: constructs URL from current config
    - Absolute URL: extracts the key portion, then constructs from current config

    Args:
        value: The stored cover_image_url value (object key or full URL),
               or None.

    Returns:
        Full public URL string, or None if value is None/empty.
    """
    if not value:
        return None

    # If the value is already an absolute URL, extract the object key
    # from the path portion (everything after the bucket prefix).
    if value.startswith("http://") or value.startswith("https://"):
        # Extract the path after the bucket/public-url prefix.
        # The URL format is: {r2_public_url}/covers/<uuid>.<ext>
        # But we don't know the old r2_public_url, so we look for "/covers/"
        if "/covers/" in value:
            idx = value.index("/covers/")
            object_key = value[idx + 1:]  # "covers/<uuid>.<ext>"
        else:
            # Can't parse — return as-is
            return value
    else:
        object_key = value

    return f"{settings.r2_public_url.rstrip('/')}/{object_key.lstrip('/')}"


def build_ref_public_url(value: str | None) -> str | None:
    """Construct a full public URL for a character reference image.

    Same logic as build_cover_public_url but handles the
    characters/<uuid>/refs/ prefix.

    Args:
        value: The stored image_url value (object key or full URL), or None.

    Returns:
        Full public URL string, or None if value is None/empty.
    """
    if not value:
        return None

    if value.startswith("http://") or value.startswith("https://"):
        # Extract key portion from absolute URL
        if "/characters/" in value:
            idx = value.index("/characters/")
            object_key = value[idx + 1:]
        else:
            return value
    else:
        object_key = value

    return f"{settings.r2_public_url.rstrip('/')}/{object_key.lstrip('/')}"


def build_scene_image_public_url(value: str | None) -> str | None:
    """Construct a full public URL for a scene image.

    Handles the segments/<uuid>/scene.<ext> prefix.

    Args:
        value: The stored image_url value (object key or full URL), or None.

    Returns:
        Full public URL string, or None if value is None/empty.
    """
    if not value:
        return None

    # If already starts with data:, return None (temp/transient)
    if value.startswith("data:"):
        return None

    if value.startswith("http://") or value.startswith("https://"):
        if "/segments/" in value:
            idx = value.index("/segments/")
            object_key = value[idx + 1:]
        else:
            return value
    else:
        object_key = value

    return f"{settings.r2_public_url.rstrip('/')}/{object_key.lstrip('/')}"


class StorageError(Exception):
    """Raised when a storage operation fails."""


class StorageService:
    """Async-safe wrapper around boto3 for R2/MinIO object storage."""

    def __init__(self) -> None:
        self._client: Optional[boto3.client] = None

    def _get_client(self):
        """Lazily create and cache the S3-compatible client."""
        if self._client is None:
            self._client = boto3.client(
                "s3",
                endpoint_url=settings.r2_endpoint,
                aws_access_key_id=settings.r2_access_key,
                aws_secret_access_key=settings.r2_secret_key,
                region_name=settings.aws_region,
                config=BotoConfig(
                    signature_version="s3v4",
                    retries={"max_attempts": 3, "mode": "standard"},
                ),
            )
        return self._client

    # ------------------------------------------------------------------
    # Cover image operations
    # ------------------------------------------------------------------

    async def upload_cover_image(
        self,
        story_id: uuid.UUID,
        file_content: bytes,
        file_extension: str,
    ) -> str:
        """Upload a cover image to object storage.

        Args:
            story_id: The story UUID (used to build the object key).
            file_content: Raw bytes of the image file.
            file_extension: Lowercase extension including dot (e.g., ".png").

        Returns:
            The object key (e.g. "covers/<uuid>.png"), NOT a full URL.
            The public URL is assembled at response time from the current
            config so domain changes propagate instantly to all records.

        Raises:
            StorageError: If the upload fails or the file type is unsupported.
        """
        ext = file_extension.lower()
        if ext not in ALLOWED_COVER_EXTENSIONS:
            raise StorageError(
                f"Unsupported file type '{ext}'. "
                f"Allowed: {', '.join(ALLOWED_COVER_EXTENSIONS)}"
            )

        if len(file_content) > MAX_COVER_SIZE_BYTES:
            raise StorageError(
                f"File too large ({len(file_content)} bytes). "
                f"Maximum: {MAX_COVER_SIZE_BYTES} bytes."
            )

        content_type = ALLOWED_COVER_MIME_TYPES.get(ext, "application/octet-stream")
        object_key = f"covers/{story_id}{ext}"

        try:
            client = self._get_client()
            client.put_object(
                Bucket=settings.r2_bucket,
                Key=object_key,
                Body=BytesIO(file_content),
                ContentType=content_type,
                CacheControl="public, max-age=86400",
            )
        except (BotoCoreError, ClientError) as exc:
            raise StorageError(f"Failed to upload cover image: {exc}") from exc

        return object_key

    # ------------------------------------------------------------------
    # Scene image operations (Stage 1 generation output)
    # ------------------------------------------------------------------

    async def upload_scene_image(
        self,
        segment_id: uuid.UUID,
        file_content: bytes,
        file_extension: str = ".png",
    ) -> str:
        """Upload a Stage 1 scene image to object storage.

        Args:
            segment_id: The segment UUID (used to build the object key).
            file_content: Raw bytes of the generated image.
            file_extension: Lowercase extension including dot (default ".png").

        Returns:
            The object key (e.g. "segments/<uuid>/scene.png"), NOT a full URL.
            The public URL is assembled at response time from the current
            config so domain changes propagate instantly to all records.

        Raises:
            StorageError: If the upload fails.
        """
        ext = file_extension.lower()
        content_type = (
            ALLOWED_COVER_MIME_TYPES.get(ext, "image/png")
        )
        object_key = f"segments/{segment_id}/scene{ext}"

        try:
            client = self._get_client()
            client.put_object(
                Bucket=settings.r2_bucket,
                Key=object_key,
                Body=BytesIO(file_content),
                ContentType=content_type,
                CacheControl="public, max-age=86400",
            )
        except (BotoCoreError, ClientError) as exc:
            raise StorageError(f"Failed to upload scene image: {exc}") from exc

        return object_key

    async def upload_scene_thumbnail(
        self,
        segment_id: uuid.UUID,
        file_content: bytes,
        file_extension: str = ".png",
    ) -> str:
        """Upload a Stage 1 scene image thumbnail to object storage.

        Args:
            segment_id: The segment UUID.
            file_content: Raw bytes of the thumbnail image.
            file_extension: Lowercase extension including dot (default ".png").

        Returns:
            The object key (e.g. "segments/<uuid>/thumb.png").

        Raises:
            StorageError: If the upload fails.
        """
        ext = file_extension.lower()
        content_type = (
            ALLOWED_COVER_MIME_TYPES.get(ext, "image/png")
        )
        object_key = f"segments/{segment_id}/thumb{ext}"

        try:
            client = self._get_client()
            client.put_object(
                Bucket=settings.r2_bucket,
                Key=object_key,
                Body=BytesIO(file_content),
                ContentType=content_type,
                CacheControl="public, max-age=86400",
            )
        except (BotoCoreError, ClientError) as exc:
            raise StorageError(
                f"Failed to upload scene thumbnail: {exc}"
            ) from exc

        return object_key

    async def delete_cover_image(self, story_id: uuid.UUID, file_extension: str) -> None:
        """Delete a cover image from object storage.

        Args:
            story_id: The story UUID.
            file_extension: The original file extension used for upload.

        Raises:
            StorageError: If the deletion fails.
        """
        object_key = f"covers/{story_id}{file_extension.lower()}"
        try:
            client = self._get_client()
            client.delete_object(
                Bucket=settings.r2_bucket,
                Key=object_key,
            )
        except (BotoCoreError, ClientError) as exc:
            raise StorageError(f"Failed to delete cover image: {exc}") from exc

    # ------------------------------------------------------------------
    # Character reference image operations
    # ------------------------------------------------------------------

    async def upload_character_ref(
        self,
        character_id: uuid.UUID,
        file_content: bytes,
        file_extension: str,
    ) -> str:
        """Upload a character reference image to object storage.

        Args:
            character_id: The character UUID (used to build the object key).
            file_content: Raw bytes of the image file.
            file_extension: Lowercase extension including dot (e.g., ".png").

        Returns:
            The object key (e.g. "characters/<uuid>/refs/<uuid>.png"),
            NOT a full URL. The public URL is assembled at response time.

        Raises:
            StorageError: If the upload fails or the file type is unsupported.
        """
        ext = file_extension.lower()
        if ext not in ALLOWED_REF_EXTENSIONS:
            raise StorageError(
                f"Unsupported file type '{ext}'. "
                f"Allowed: {', '.join(ALLOWED_REF_EXTENSIONS)}"
            )

        if len(file_content) > MAX_REF_SIZE_BYTES:
            raise StorageError(
                f"File too large ({len(file_content)} bytes). "
                f"Maximum: {MAX_REF_SIZE_BYTES} bytes."
            )

        content_type = ALLOWED_REF_MIME_TYPES.get(ext, "application/octet-stream")
        object_key = f"characters/{character_id}/refs/{uuid.uuid4()}{ext}"

        try:
            client = self._get_client()
            client.put_object(
                Bucket=settings.r2_bucket,
                Key=object_key,
                Body=BytesIO(file_content),
                ContentType=content_type,
                CacheControl="public, max-age=86400",
            )
        except (BotoCoreError, ClientError) as exc:
            raise StorageError(f"Failed to upload character ref image: {exc}") from exc

        return object_key

    async def delete_character_ref(self, object_key: str) -> None:
        """Delete a character reference image from object storage.

        Args:
            object_key: The storage object key to delete.

        Raises:
            StorageError: If the deletion fails.
        """
        try:
            client = self._get_client()
            client.delete_object(
                Bucket=settings.r2_bucket,
                Key=object_key,
            )
        except (BotoCoreError, ClientError) as exc:
            raise StorageError(
                f"Failed to delete character ref image: {exc}"
            ) from exc
