"""Google Gemini provider adapter.

Gemini is a multimodal model supporting:
- Image generation (Stage 1 scene images)
- Text generation (LLM-assisted auto-segmentation, character suggestions)
- No video generation capability

Uses the official google-genai Python SDK. API key is read from
DRAMATIX_GEMINI_API_KEY at adapter instantiation time.

SDK calls are synchronous, so we use asyncio.to_thread to avoid
blocking the event loop in async FastAPI handlers.

See docs/Dramatix/architecture.md#adapter-pattern for the full adapter spec.
"""

import asyncio
import time
from typing import Any

from google import genai

from app.config import settings
from app.adapters.base import (
    BaseModelAdapter,
    Capabilities,
    ImageResult,
    TextResult,
    VideoResult,
)

# Model IDs — read from environment, with sensible defaults
GEMINI_TEXT_MODEL = settings.gemini_text_model
GEMINI_IMAGE_MODEL = settings.gemini_image_model


class GeminiAdapter(BaseModelAdapter):
    """Adapter for the Google Gemini API.

    Gemini generates high-quality scene images for Stage 1 and handles
    text generation for LLM-assisted features (scene auto-segmentation,
    character suggestions). It does not support video generation.
    """

    def __init__(self) -> None:
        """Initialize the Gemini adapter with the API key from settings."""
        self._api_key = settings.gemini_api_key
        self._client: genai.Client | None = None

    def _get_client(self) -> genai.Client:
        """Get or create the genai Client (synchronous, use via to_thread)."""
        if self._client is None:
            if not self._api_key:
                raise RuntimeError(
                    "Gemini API key is not configured. "
                    "Set DRAMATIX_GEMINI_API_KEY in your environment."
                )
            self._client = genai.Client(api_key=self._api_key)
        return self._client

    # ------------------------------------------------------------------
    # Image Generation
    # ------------------------------------------------------------------

    async def generate_image(
        self, prompt: dict, ref_images: list[str] | None = None
    ) -> ImageResult:
        """Generate a scene image using Gemini's Imagen model.

        Args:
            prompt: Stage 1 prompt dict with scene, characters, mood.
            ref_images: Optional list of reference image URLs (not yet
                supported via Gemini Imagen; stored for future use).

        Returns:
            ImageResult: Normalized generation result.

        Raises:
            RuntimeError: If the API key is missing or the API call fails.
        """
        client = self._get_client()
        image_prompt = self._build_image_prompt(prompt)

        def _call() -> ImageResult:
            start_time = time.monotonic()
            try:
                response = client.models.generate_images(
                    model=GEMINI_IMAGE_MODEL,
                    prompt=image_prompt,
                    config={"number_of_images": 1, "aspect_ratio": "16:9"},
                )
                elapsed_ms = int((time.monotonic() - start_time) * 1000)

                if not response.generated_images:
                    raise RuntimeError("Gemini Imagen returned no images")

                image = response.generated_images[0]
                # For now, return the image data as a data URL.
                # In a future slice, images will be uploaded to R2/MinIO.
                if image.image and image.image.image_bytes:
                    import base64
                    b64 = base64.b64encode(image.image.image_bytes).decode()
                    image_url = f"data:image/png;base64,{b64}"
                else:
                    image_url = ""

                return ImageResult(
                    image_url=image_url,
                    thumbnail_url=image_url,
                    width=1024,
                    height=576,
                    generation_time_ms=elapsed_ms,
                    provider="Gemini",
                    model_id=GEMINI_IMAGE_MODEL,
                    raw_response={"prompt": image_prompt},
                )
            except Exception as e:
                raise RuntimeError(f"Gemini image generation failed: {e}") from e

        return await asyncio.to_thread(_call)

    # ------------------------------------------------------------------
    # Video Generation (unsupported)
    # ------------------------------------------------------------------

    async def generate_video(
        self,
        prompt: dict,
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        """Gemini does not support video generation.

        Raises:
            NotImplementedError: Always raised — Gemini is video-incapable.
        """
        raise NotImplementedError("Gemini does not support video generation")

    # ------------------------------------------------------------------
    # Text Generation
    # ------------------------------------------------------------------

    async def generate_text(
        self, prompt: str, *, max_tokens: int = 2048
    ) -> TextResult:
        """Generate text using the Gemini API (LLM call).

        Uses the gemini-2.0-flash model for fast, cost-effective text
        generation. This is transparently routed by the ModelRouter
        for scene auto-segmentation and character suggestions.

        Args:
            prompt: Natural language instruction for the LLM.
            max_tokens: Maximum output tokens (default 2048).

        Returns:
            TextResult: Normalized text generation result.

        Raises:
            RuntimeError: If the API key is missing or the API call fails.
        """
        client = self._get_client()

        def _call() -> TextResult:
            start_time = time.monotonic()
            try:
                response = client.models.generate_content(
                    model=GEMINI_TEXT_MODEL,
                    contents=prompt,
                    config={
                        "max_output_tokens": max_tokens,
                        "temperature": 0.7,
                    },
                )
                elapsed_ms = int((time.monotonic() - start_time) * 1000)

                text = response.text or ""

                # Extract token usage if available
                tokens_used = 0
                if hasattr(response, "usage_metadata") and response.usage_metadata:
                    tokens_used = getattr(
                        response.usage_metadata, "total_token_count", 0
                    )

                return TextResult(
                    text=text,
                    tokens_used=tokens_used,
                    generation_time_ms=elapsed_ms,
                    provider="Gemini",
                    model_id=GEMINI_TEXT_MODEL,
                    raw_response={
                        "candidates": (
                            len(response.candidates)
                            if response.candidates
                            else 0
                        ),
                    },
                )
            except Exception as e:
                raise RuntimeError(f"Gemini text generation failed: {e}") from e

        return await asyncio.to_thread(_call)

    # ------------------------------------------------------------------
    # Prompt Translation
    # ------------------------------------------------------------------

    def translate_prompt(self, dramatix_prompt: dict[str, Any]) -> dict[str, Any]:
        """Translate a Dramatix-format prompt to Gemini-native format.

        For Gemini, prompts are primarily natural language strings.
        This method converts the structured Dramatix prompt dict into
        a text description that Gemini's image models can interpret.

        Args:
            dramatix_prompt: Dramatix prompt dict with scene, characters, mood.

        Returns:
            Provider-native prompt dict with a 'text' key containing the
            natural-language description.
        """
        text_prompt = self._build_image_prompt(dramatix_prompt)
        return {
            "text": text_prompt,
            "model": GEMINI_IMAGE_MODEL,
            "aspect_ratio": dramatix_prompt.get("aspect_ratio", "16:9"),
        }

    # ------------------------------------------------------------------
    # Health Check
    # ------------------------------------------------------------------

    async def check_health(self) -> bool:
        """Check if the Gemini API is reachable and authenticated.

        Sends a minimal text generation request to verify connectivity.

        Returns:
            True if the provider is available and authenticated.
        """
        if not self._api_key:
            return False

        client = self._get_client()

        def _call() -> bool:
            try:
                response = client.models.generate_content(
                    model=GEMINI_TEXT_MODEL,
                    contents="Ping.",
                    config={"max_output_tokens": 1},
                )
                return response is not None and response.text is not None
            except Exception:
                return False

        return await asyncio.to_thread(_call)

    # ------------------------------------------------------------------
    # Capabilities
    # ------------------------------------------------------------------

    def get_capabilities(self) -> Capabilities:
        return Capabilities(
            supports_images=True,
            supports_video=False,
            supports_text=True,
            max_video_duration_ms=0,
            max_reference_images=1,
            tags=["image-model", "text-model", "high-quality-stills"],
        )

    # ------------------------------------------------------------------
    # Internal helpers
    # ------------------------------------------------------------------

    @staticmethod
    def _build_image_prompt(prompt: dict[str, Any]) -> str:
        """Build a natural-language image generation prompt from the
        structured Dramatix prompt dict.

        Args:
            prompt: Dramatix prompt dict with scene, characters, mood.

        Returns:
            A descriptive string suitable for Imagen image generation.
        """
        parts: list[str] = []

        # Scene setting
        setting = prompt.get("scene", {}).get("setting", {})
        if setting:
            location = setting.get("location", "")
            time_of_day = setting.get("time", "")
            atmosphere = setting.get("atmosphere", "")
            if location or time_of_day:
                setting_str = f"Location: {location or 'unknown'}"
                if time_of_day:
                    setting_str += f", time of day: {time_of_day}"
                if atmosphere:
                    setting_str += f", atmosphere: {atmosphere}"
                parts.append(setting_str)

        # Mood
        mood = prompt.get("scene", {}).get("mood", "") or prompt.get("mood", "")
        if mood:
            parts.append(f"Mood: {mood}")

        # Characters
        characters = prompt.get("characters", [])
        if characters:
            char_descs = []
            for char in characters:
                if isinstance(char, dict):
                    name = char.get("name", "")
                    visuals = char.get("visual_attributes", {})
                    desc = name
                    if visuals:
                        age = visuals.get("age", "")
                        appearance = visuals.get("appearance", "")
                        clothing = visuals.get("clothing", "")
                        detail_parts = [
                            p for p in [age, appearance, clothing] if p
                        ]
                        if detail_parts:
                            desc += f" ({', '.join(detail_parts)})"
                    char_descs.append(desc)
                elif isinstance(char, str):
                    char_descs.append(char)
            if char_descs:
                parts.append("Characters: " + ", ".join(char_descs))

        # Combine into a single prompt
        base = "\n".join(parts) if parts else prompt.get("description", "")

        # Add style guidance
        full_prompt = (
            "Create a cinematic still image of a scene. "
            "Digital art, high quality, dramatic lighting.\n\n"
            f"{base}"
        )
        return full_prompt
