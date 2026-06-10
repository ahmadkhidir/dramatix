"""Base adapter protocol for AI model providers.

All provider adapters must implement this interface to be pluggable
via the ModelRouter service.
"""

from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Any


@dataclass
class ImageResult:
    """Normalized result from an image generation call."""

    image_url: str
    thumbnail_url: str
    width: int
    height: int
    generation_time_ms: int
    provider: str
    model_id: str
    image_bytes: bytes | None = None
    """Raw image bytes from the provider. May be None if the provider
    returned a URL instead of raw bytes. When present, the caller
    should upload these bytes to object storage and replace the
    image_url with a persistent storage URL."""
    thumbnail_bytes: bytes | None = None
    """Raw thumbnail bytes. Same semantics as image_bytes."""
    raw_response: dict[str, Any] = field(default_factory=dict)


@dataclass
class VideoResult:
    """Normalized result from a video generation call."""

    video_url: str
    thumbnail_url: str
    duration_ms: int
    width: int
    height: int
    fps: int
    file_size_bytes: int
    generation_time_ms: int
    provider: str
    model_id: str
    raw_response: dict[str, Any] = field(default_factory=dict)


@dataclass
class TextResult:
    """Normalized result from a text generation (LLM) call.

    Used for scene auto-segmentation, character suggestions, and
    other LLM-assisted features.
    """

    text: str
    tokens_used: int
    generation_time_ms: int
    provider: str
    model_id: str
    raw_response: dict[str, Any] = field(default_factory=dict)


@dataclass
class Capabilities:
    """Provider capabilities for model routing decisions."""

    supports_images: bool = False
    supports_video: bool = False
    supports_text: bool = False
    max_video_duration_ms: int = 60_000
    max_reference_images: int = 1
    supported_resolutions: list[str] = field(default_factory=list)
    tags: list[str] = field(default_factory=list)


class BaseModelAdapter(ABC):
    """Abstract base class for all AI provider adapters."""

    @abstractmethod
    async def generate_image(
        self, prompt: dict[str, Any], ref_images: list[str] | None = None
    ) -> ImageResult:
        """Generate a scene image from a Dramatix-format prompt.

        Args:
            prompt: Stage 1 prompt dict with scene, characters, mood.
            ref_images: Optional list of reference image URLs (max 3).

        Returns:
            ImageResult: Normalized generation result.
        """
        ...

    @abstractmethod
    async def generate_video(
        self,
        prompt: dict[str, Any],
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        """Generate a video segment from a Dramatix-format prompt.

        Args:
            prompt: Stage 2 prompt dict with dialogue, characters, emotion.
            scene_image_url: Stage 1 scene image URL as visual anchor.
            ref_images: Optional character reference images (max 2).

        Returns:
            VideoResult: Normalized generation result.
        """
        ...

    @abstractmethod
    def translate_prompt(self, dramatix_prompt: dict[str, Any]) -> dict[str, Any]:
        """Translate a Dramatix-format prompt to the provider's native format.

        Args:
            dramatix_prompt: Dramatix prompt dict.

        Returns:
            Provider-native prompt dict with tokens, parameters.
        """
        ...

    @abstractmethod
    async def generate_text(
        self, prompt: str, *, max_tokens: int = 2048
    ) -> TextResult:
        """Generate text from a natural language prompt (LLM call).

        Used for scene auto-segmentation, character suggestions, and
        other LLM-assisted creative features. Transparently routed to
        the cheapest capable provider.

        Args:
            prompt: Natural language instruction for the LLM.
            max_tokens: Maximum output tokens.

        Returns:
            TextResult: Normalized text generation result.
        """
        ...

    @abstractmethod
    async def check_health(self) -> bool:
        """Check if the provider API is reachable and healthy.

        Returns:
            True if the provider is available.
        """
        ...

    @abstractmethod
    def get_capabilities(self) -> Capabilities:
        """Return this provider's capabilities for routing decisions.

        Returns:
            Capabilities dataclass with supported features and limits.
        """
        ...
