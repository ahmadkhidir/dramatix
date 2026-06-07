"""AI provider adapters — abstraction layer for external model APIs.

Each adapter implements BaseModelAdapter with methods:
- generate_image(prompt) -> ImageResult
- generate_video(prompt) -> VideoResult
- generate_text(prompt) -> TextResult
- translate_prompt(dramatix_prompt) -> provider_prompt
- check_health() -> bool
- get_capabilities() -> Capabilities

Adapters isolate provider-specific logic, enabling multi-model routing
and fallback without changing core generation code.

Available adapters:
    KlingAdapter — image + video (Spotlight tier)
    VeoAdapter  — video only (Limelight tier)
    SoraAdapter — video only (Premiere tier)
    GeminiAdapter — image + text (Stage 1 scene images + LLM auto-segmentation)
"""
