"""Google Gemini provider adapter.

Placeholder — will be implemented in Slice 1.8 (Stage 1: Scene Image Generation).
Gemini is an image-only model (no video generation capability).
"""

from app.adapters.base import (
    BaseModelAdapter,
    Capabilities,
    ImageResult,
    VideoResult,
)


class GeminiAdapter(BaseModelAdapter):
    """Adapter for the Google Gemini image generation API.

    Gemini generates high-quality scene images for Stage 1 of the
    Dramatix two-stage pipeline. It does not support video generation.
    """

    async def generate_image(
        self, prompt: dict, ref_images: list[str] | None = None
    ) -> ImageResult:
        """Generate a scene image using the Gemini API.

        Args:
            prompt: Stage 1 prompt dict with scene, characters, mood.
            ref_images: Optional list of reference image URLs (max 3).

        Returns:
            ImageResult: Normalized generation result.
        """
        raise NotImplementedError("Gemini image generation not yet implemented")

    async def generate_video(
        self,
        prompt: dict,
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        """Gemini does not support video generation.

        Raises:
            NotImplementedError: Always raised — Gemini is image-only.
        """
        raise NotImplementedError("Gemini does not support video generation")

    def translate_prompt(self, dramatix_prompt: dict) -> dict:
        raise NotImplementedError("Gemini prompt translation not yet implemented")

    async def check_health(self) -> bool:
        return False

    def get_capabilities(self) -> Capabilities:
        return Capabilities(
            supports_images=True,
            supports_video=False,
            max_video_duration_ms=0,
            max_reference_images=3,
            tags=["image-model", "high-quality-stills"],
        )
