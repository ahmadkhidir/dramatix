"""Google Veo provider adapter.

Placeholder — will be implemented in Slice 2.1 (Model Abstraction Layer).
Veo is a video-only model (no image generation capability).
"""

from app.adapters.base import (
    BaseModelAdapter,
    Capabilities,
    ImageResult,
    VideoResult,
)


class VeoAdapter(BaseModelAdapter):
    """Adapter for the Google Veo video generation API."""

    async def generate_image(
        self, prompt: dict, ref_images: list[str] | None = None
    ) -> ImageResult:
        raise NotImplementedError("Veo does not support image generation")

    async def generate_video(
        self,
        prompt: dict,
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        raise NotImplementedError("Veo video generation not yet implemented")

    def translate_prompt(self, dramatix_prompt: dict) -> dict:
        raise NotImplementedError("Veo prompt translation not yet implemented")

    async def check_health(self) -> bool:
        return False

    def get_capabilities(self) -> Capabilities:
        return Capabilities(
            supports_images=False,
            supports_video=True,
            max_video_duration_ms=90_000,
            max_reference_images=3,
            tags=["limelight", "expressive-faces"],
        )
