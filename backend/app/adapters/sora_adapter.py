"""OpenAI Sora provider adapter.

Placeholder — will be implemented in Slice 2.1 (Model Abstraction Layer).
"""

from app.adapters.base import (
    BaseModelAdapter,
    Capabilities,
    ImageResult,
    VideoResult,
)


class SoraAdapter(BaseModelAdapter):
    """Adapter for the OpenAI Sora video generation API."""

    async def generate_image(
        self, prompt: dict, ref_images: list[str] | None = None
    ) -> ImageResult:
        raise NotImplementedError("Sora image generation not yet implemented")

    async def generate_video(
        self,
        prompt: dict,
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        raise NotImplementedError("Sora video generation not yet implemented")

    def translate_prompt(self, dramatix_prompt: dict) -> dict:
        raise NotImplementedError("Sora prompt translation not yet implemented")

    async def check_health(self) -> bool:
        return False

    def get_capabilities(self) -> Capabilities:
        return Capabilities(
            supports_images=False,
            supports_video=True,
            max_video_duration_ms=120_000,
            max_reference_images=2,
            tags=["premiere", "cinematic"],
        )
