"""AI provider adapters — abstraction layer for external model APIs.

Each adapter implements BaseModelAdapter with methods:
- generate_image(prompt) -> ImageResult
- generate_video(prompt) -> VideoResult
- translate_prompt(dramatix_prompt) -> provider_prompt
- check_health() -> bool
- get_capabilities() -> Capabilities

Adapters isolate provider-specific logic, enabling multi-model routing
and fallback without changing core generation code.
"""
