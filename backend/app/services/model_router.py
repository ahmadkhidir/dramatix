"""ModelRouter service — routes generation requests to AI provider adapters.

For MVP (Phase 1), routes to a single provider per stage:
- Stage 1 (image): GeminiAdapter
- Stage 2 (video): Not yet available in MVP

In Phase 2 (S-2.1), this expands to multi-provider routing with
Spotlight/Limelight/Premiere labels and fallback logic.

See docs/Dramatix/architecture.md#model-abstraction-layer.
"""

from typing import Optional

from app.adapters.base import BaseModelAdapter, Capabilities
from app.adapters.gemini_adapter import GeminiAdapter


class ModelRouter:
    """Routes generation requests to the appropriate AI provider adapter.

    In MVP, this is a simple lookup. In Phase 2, this becomes a
    full routing service with tier labels, fallback, and health checks.
    """

    def __init__(self) -> None:
        """Initialize the model router with available adapters."""
        self._adapters: dict[str, BaseModelAdapter] = {
            "gemini": GeminiAdapter(),
        }

    # ------------------------------------------------------------------
    # Adapter resolution
    # ------------------------------------------------------------------

    def get_adapter(self, stage: str) -> Optional[BaseModelAdapter]:
        """Get the adapter for a given pipeline stage.

        Args:
            stage: "stage1" for image generation, "stage2" for video.

        Returns:
            The BaseModelAdapter instance, or None if no adapter is available.
        """
        # For MVP, Gemini handles Stage 1 (image generation).
        # Stage 2 (video) is not yet available.
        if stage == "stage1":
            return self._adapters.get("gemini")
        return None

    def get_adapter_by_provider(self, provider: str) -> Optional[BaseModelAdapter]:
        """Get an adapter by provider name.

        Args:
            provider: Lowercase provider name (e.g., "gemini").

        Returns:
            The BaseModelAdapter instance, or None if not found.
        """
        return self._adapters.get(provider.lower())

    # ------------------------------------------------------------------
    # Health & capabilities
    # ------------------------------------------------------------------

    async def check_health(self, provider: str) -> bool:
        """Check if a provider is healthy.

        Args:
            provider: Lowercase provider name.

        Returns:
            True if the provider is reachable and authenticated.
        """
        adapter = self._adapters.get(provider.lower())
        if adapter is None:
            return False
        return await adapter.check_health()

    def get_capabilities(self, provider: str) -> Optional[Capabilities]:
        """Get the capabilities of a provider.

        Args:
            provider: Lowercase provider name.

        Returns:
            Capabilities dataclass, or None if provider not found.
        """
        adapter = self._adapters.get(provider.lower())
        if adapter is None:
            return None
        return adapter.get_capabilities()
