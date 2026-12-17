from __future__ import annotations

from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BASE_DIR = Path(__file__).resolve().parents[3]
SERVER_DIR = BASE_DIR / "server"
CONTENT_DIR = BASE_DIR / "content"


class Settings(BaseSettings):
    app_name: str = "EarthGoGreen API"
    environment: str = "dev"
    api_v1_prefix: str = "/api/v1"

    database_url: str = "sqlite+aiosqlite:///./earthgogreen.db"
    help_dir: Path = SERVER_DIR / "data" / "help"
    jwt_secret: str = "earthgogreen-dev-secret-change-me-please-32"
    jwt_algorithm: str = "HS256"
    access_token_minutes: int = 30
    refresh_token_days: int = 30

    gemini_api_key: str = ""
    gemini_model: str = "gemini-3.5-flash-lite"
    # Model cadangan bila model utama kena 429/5xx (dipisah koma).
    gemini_fallback_models: str = "gemini-flash-lite-latest,gemini-3.1-flash-lite"
    google_client_ids: str = ""
    # Toleransi jam perangkat/server saat memverifikasi ID token Google.
    google_clock_skew_seconds: int = 120

    upload_dir: Path = SERVER_DIR / "data" / "uploads"
    avatar_dir: Path = SERVER_DIR / "data" / "avatars"
    max_upload_mb: int = 8
    max_avatar_mb: int = 2

    daily_scan_limit: int = 10
    global_daily_scan_limit: int = 500
    # Kosong = tidak ada origin browser yang diizinkan (APK mobile tidak butuh CORS).
    # Pisahkan dengan koma bila ada web client resmi.
    cors_origins: str = ""
    seed_on_startup: bool = True

    # Rate limit in-memory per IP per menit.
    rate_limit_enabled: bool = True
    rate_limit_auth_per_minute: int = 10
    rate_limit_register_per_minute: int = 6
    rate_limit_scan_per_minute: int = 12
    rate_limit_barcode_per_minute: int = 30
    rate_limit_support_per_minute: int = 5
    rate_limit_default_per_minute: int = 240

    model_config = SettingsConfigDict(
        env_file=SERVER_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def google_client_id_list(self) -> list[str]:
        return [value.strip() for value in self.google_client_ids.split(",") if value.strip()]

    @property
    def cors_origin_list(self) -> list[str]:
        value = self.cors_origins.strip()
        if not value or value == "*":
            return []
        return [origin.strip() for origin in value.split(",") if origin.strip()]

    @property
    def is_production(self) -> bool:
        return self.environment.strip().lower() == "production"


settings = Settings()
