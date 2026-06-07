"""Application configuration loaded from environment variables.

Uses Pydantic's BaseSettings for 12-factor app configuration.
All values have sensible defaults for local development.
"""

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings loaded from environment variables."""

    model_config = SettingsConfigDict(
        env_prefix="DRAMATIX_",
        env_file=".env",
        env_file_encoding="utf-8",
    )

    # Application
    app_name: str = "Dramatix"
    app_version: str = "0.1.0"
    debug: bool = True
    environment: str = "local"

    # Database
    database_url: str = (
        "postgresql+asyncpg://dramatix:dramatix@localhost:5432/dramatix"
    )
    database_url_sync: str = (
        "postgresql://dramatix:dramatix@localhost:5432/dramatix"
    )
    database_pool_size: int = 5
    database_pool_overflow: int = 10

    # Redis
    redis_url: str = "redis://localhost:6379/0"

    # R2 / MinIO
    r2_endpoint: str = "http://localhost:9000"
    r2_access_key: str = "minioadmin"
    r2_secret_key: str = "minioadmin"
    r2_bucket: str = "dramatix-dev"
    r2_public_url: str = "http://localhost:9000/dramatix-dev"

    # Firebase Auth
    firebase_project_id: str = ""
    firebase_credentials_json: str = ""
    mock_auth: bool = True  # Bypass Firebase in local dev; set to False in prod

    # AI Providers
    kling_api_key: str = ""
    veo_api_key: str = ""
    sora_api_key: str = ""
    gemini_api_key: str = ""

    # AI Model IDs (swappable per environment without code changes)
    gemini_text_model: str = "gemini-flash-lite-latest"
    gemini_image_model: str = "gemini-3.1-flash-image"
    veo_video_model: str = "veo-3.1-lite-generate-preview"

    # AWS
    aws_region: str = "eu-central-1"
    sqs_generation_queue_url: str = ""

    # Stripe
    stripe_secret_key: str = ""
    stripe_webhook_secret: str = ""

    # CORS
    cors_origins: list[str] = ["*"]


settings = Settings()
