"""Kling AI provider adapter.

Placeholder — will be implemented in Slice 1.8 (Stage 1: Scene Image Generation).
"""

from app.adapters.base import (
    BaseModelAdapter,
    Capabilities,
    ImageResult,
    VideoResult,
)


class KlingAdapter(BaseModelAdapter):
    """Adapter for the Kling AI image/video generation API."""

    async def generate_image(
        self, prompt: dict, ref_images: list[str] | None = None
    ) -> ImageResult:
        raise NotImplementedError("Kling image generation not yet implemented")

    async def generate_video(
        self,
        prompt: dict,
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        raise NotImplementedError("Kling video generation not yet implemented")

    def translate_prompt(self, dramatix_prompt: dict) -> dict:
        raise NotImplementedError("Kling prompt translation not yet implemented")

    async def check_health(self) -> bool:
        return False

    def get_capabilities(self) -> Capabilities:
        return Capabilities(
            supports_images=True,
            supports_video=True,
            max_video_duration_ms=60_000,
            max_reference_images=3,
            tags=["spotlight", "balanced"],
        )
