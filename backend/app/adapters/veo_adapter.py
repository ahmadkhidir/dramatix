"""Google Veo provider adapter.

Veo is Google's video generation model. It produces high-quality
cinematic video with expressive faces and dialogue synchronization.

Uses httpx for async REST API calls. API key is read from
DRAMATIX_VEO_API_KEY at adapter instantiation time.

See docs/Dramatix/architecture.md#adapter-pattern for the full adapter spec.
"""

import time
from typing import Any

import httpx

from app.config import settings
from app.adapters.base import (
    BaseModelAdapter,
    Capabilities,
    ImageResult,
    VideoResult,
)

# Model ID — read from environment
VEO_VIDEO_MODEL = settings.veo_video_model


class VeoAdapter(BaseModelAdapter):
    """Adapter for the Google Veo video generation API.

    Veo generates expressive, cinematic video for Stage 2 of the
    Dramatix two-stage pipeline. It does not support image generation.
    """

    # Default Veo endpoint (Vertex AI REST API)
    _BASE_URL = "https://generativelanguage.googleapis.com/v1beta"

    def __init__(self) -> None:
        """Initialize the Veo adapter with the API key from settings."""
        self._api_key = settings.veo_api_key
        self._client: httpx.AsyncClient | None = None

    async def _get_client(self) -> httpx.AsyncClient:
        """Get or create an httpx async client."""
        if self._client is None:
            self._client = httpx.AsyncClient(timeout=120.0)
        return self._client

    def _check_key(self) -> None:
        """Verify the API key is configured."""
        if not self._api_key:
            raise RuntimeError(
                "Veo API key is not configured. "
                "Set DRAMATIX_VEO_API_KEY in your environment."
            )

    # ------------------------------------------------------------------
    # Image Generation (unsupported)
    # ------------------------------------------------------------------

    async def generate_image(
        self, prompt: dict, ref_images: list[str] | None = None
    ) -> ImageResult:
        """Veo does not support image generation.

        Raises:
            NotImplementedError: Always raised — Veo is video-only.
        """
        raise NotImplementedError("Veo does not support image generation")

    # ------------------------------------------------------------------
    # Video Generation
    # ------------------------------------------------------------------

    async def generate_video(
        self,
        prompt: dict,
        scene_image_url: str,
        ref_images: list[str] | None = None,
    ) -> VideoResult:
        """Generate a video segment using the Veo API.

        Args:
            prompt: Stage 2 prompt dict with dialogue, characters, emotion.
            scene_image_url: Stage 1 scene image URL as visual anchor.
            ref_images: Optional character reference images (max 2).

        Returns:
            VideoResult: Normalized generation result.

        Raises:
            RuntimeError: If the API key is missing or the API call fails.
        """
        self._check_key()

        client = await self._get_client()
        veo_prompt = self._build_video_prompt(prompt)
        start_time = time.monotonic()

        try:
            # Veo video generation via REST API
            response = await client.post(
                f"{self._BASE_URL}/models/veo:generateVideo",
                params={"key": self._api_key},
                json={
                    "prompt": veo_prompt,
                    "image": {"url": scene_image_url} if scene_image_url else None,
                    "duration_seconds": prompt.get("duration", 30),
                },
            )
            response.raise_for_status()
            data = response.json()

            elapsed_ms = int((time.monotonic() - start_time) * 1000)

            # Extract video URL from response
            video_url = data.get("video_url", "")
            thumbnail_url = data.get("thumbnail_url", "")

            return VideoResult(
                video_url=video_url,
                thumbnail_url=thumbnail_url,
                duration_ms=data.get("duration_ms", 30000),
                width=data.get("width", 1920),
                height=data.get("height", 1080),
                fps=data.get("fps", 24),
                file_size_bytes=data.get("file_size_bytes", 0),
                generation_time_ms=elapsed_ms,
                provider="Veo",
                model_id=data.get("model_id", VEO_VIDEO_MODEL),
                raw_response=data,
            )
        except httpx.HTTPStatusError as e:
            raise RuntimeError(
                f"Veo video generation failed (HTTP {e.response.status_code}): "
                f"{e.response.text[:500]}"
            ) from e
        except Exception as e:
            raise RuntimeError(f"Veo video generation failed: {e}") from e

    # ------------------------------------------------------------------
    # Prompt Translation
    # ------------------------------------------------------------------

    def translate_prompt(self, dramatix_prompt: dict[str, Any]) -> dict[str, Any]:
        """Translate a Dramatix-format prompt to Veo-native format.

        Veo accepts natural-language descriptions. This method converts
        the structured Dramatix prompt dict into a descriptive text
        suitable for video generation.

        Args:
            dramatix_prompt: Dramatix prompt dict.

        Returns:
            Provider-native prompt dict with a 'text' key.
        """
        text_prompt = self._build_video_prompt(dramatix_prompt)
        return {
            "text": text_prompt,
            "model": VEO_VIDEO_MODEL,
            "aspect_ratio": dramatix_prompt.get("aspect_ratio", "16:9"),
        }

    # ------------------------------------------------------------------
    # Health Check
    # ------------------------------------------------------------------

    async def check_health(self) -> bool:
        """Check if the Veo API is reachable and authenticated.

        Returns:
            True if the provider is available.
        """
        if not self._api_key:
            return False

        try:
            client = await self._get_client()
            response = await client.get(
                f"{self._BASE_URL}/models/veo",
                params={"key": self._api_key},
            )
            return response.status_code < 500
        except Exception:
            return False

    # ------------------------------------------------------------------
    # Capabilities
    # ------------------------------------------------------------------

    def get_capabilities(self) -> Capabilities:
        return Capabilities(
            supports_images=False,
            supports_video=True,
            supports_text=False,
            max_video_duration_ms=90_000,
            max_reference_images=1,
            supported_resolutions=["1920x1080", "1280x720"],
            tags=["limelight", "expressive-faces", "cinematic"],
        )

    # ------------------------------------------------------------------
    # Internal helpers
    # ------------------------------------------------------------------

    @staticmethod
    def _build_video_prompt(prompt: dict[str, Any]) -> str:
        """Build a natural-language video generation prompt from the
        structured Dramatix prompt dict.

        Args:
            prompt: Dramatix Stage 2 prompt dict.

        Returns:
            A descriptive string suitable for Veo video generation.
        """
        parts: list[str] = []

        # Scene context
        scene = prompt.get("scene", {})
        setting = scene.get("setting", {})
        if setting:
            location = setting.get("location", "")
            time_of_day = setting.get("time", "")
            atmosphere = setting.get("atmosphere", "")
            if location or time_of_day:
                desc = f"A scene at {location or 'unknown'}"
                if time_of_day:
                    desc += f", during {time_of_day}"
                if atmosphere:
                    desc += f", {atmosphere} atmosphere"
                parts.append(desc)

        mood = prompt.get("mood", "")
        if mood:
            parts.append(f"The overall mood is {mood}.")

        # Dialogue
        dialogue = prompt.get("dialogue", [])
        if dialogue:
            dialogue_lines = []
            for line in dialogue:
                speaker = line.get("speaker", "Character")
                text = line.get("text", "")
                emotion = line.get("emotion", "")
                emotion_str = f" [{emotion}]" if emotion else ""
                dialogue_lines.append(f"{speaker}{emotion_str}: \"{text}\"")
            if dialogue_lines:
                parts.append("Dialogue:\n" + "\n".join(dialogue_lines))

        # Characters
        characters = prompt.get("characters", [])
        if characters:
            char_descs = []
            for char in characters:
                if isinstance(char, dict):
                    name = char.get("name", "")
                    voice = char.get("voice_attributes", {})
                    desc = name
                    if voice:
                        tone = voice.get("tone", "")
                        if tone:
                            desc += f" (voice: {tone})"
                    char_descs.append(desc)
                elif isinstance(char, str):
                    char_descs.append(char)
            if char_descs:
                parts.append(
                    "Characters in this scene: " + ", ".join(char_descs)
                )

        return "\n\n".join(parts)
