from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse

from app.api.v1 import (
    auth,
    bank,
    barcodes,
    content,
    gamification,
    health,
    provinces,
    scans,
    support,
    users,
)
from app.core.config import BASE_DIR, settings
from app.core.errors import install_exception_handlers
from app.core.http_guards import RateLimitMiddleware, SecurityHeadersMiddleware
from app.db.seed import seed_all
from app.db.session import init_db

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("earthgogreen")

DEFAULT_JWT_SECRET = "earthgogreen-dev-secret-change-me-please-32"


def _validate_production_settings() -> None:
    if not settings.is_production:
        return
    if settings.jwt_secret == DEFAULT_JWT_SECRET or len(settings.jwt_secret) < 32:
        raise RuntimeError("JWT_SECRET produksi wajib diisi minimal 32 karakter acak.")
    if settings.cors_origins.strip() == "*":
        raise RuntimeError("CORS_ORIGINS tidak boleh '*' di produksi.")
    if not settings.google_client_id_list:
        logger.warning("GOOGLE_CLIENT_IDS kosong: login Google akan ditolak.")


@asynccontextmanager
async def lifespan(_: FastAPI):
    _validate_production_settings()
    settings.upload_dir.mkdir(parents=True, exist_ok=True)
    settings.avatar_dir.mkdir(parents=True, exist_ok=True)
    settings.help_dir.mkdir(parents=True, exist_ok=True)
    await init_db()
    await seed_all()
    logger.info(
        "EarthGoGreen API siap. Mode AI: %s", "gemini" if settings.gemini_api_key else "mock"
    )
    yield


docs_enabled = not settings.is_production
app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="REST API untuk aplikasi EarthGoGreen.",
    lifespan=lifespan,
    docs_url="/docs" if docs_enabled else None,
    redoc_url="/redoc" if docs_enabled else None,
    openapi_url="/openapi.json" if docs_enabled else None,
)

# Urutan add_middleware: yang terakhir ditambahkan paling luar.
app.add_middleware(RateLimitMiddleware)
origins = settings.cors_origin_list
if origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept", "Accept-Language"],
    )
app.add_middleware(SecurityHeadersMiddleware)

install_exception_handlers(app)

api_prefix = settings.api_v1_prefix
app.include_router(health.router, prefix=api_prefix)
app.include_router(auth.router, prefix=api_prefix)
app.include_router(users.router, prefix=api_prefix)
app.include_router(scans.router, prefix=api_prefix)
app.include_router(content.router, prefix=api_prefix)
app.include_router(gamification.router, prefix=api_prefix)
app.include_router(bank.router, prefix=api_prefix)
app.include_router(provinces.router, prefix=api_prefix)
app.include_router(barcodes.router, prefix=api_prefix)
app.include_router(support.router, prefix=api_prefix)


@app.get("/")
async def root() -> dict[str, str]:
    payload = {
        "name": settings.app_name,
        "version": "0.1.0",
        "api": api_prefix,
    }
    if docs_enabled:
        payload["docs"] = "/docs"
    return payload


@app.get("/privacy", include_in_schema=False)
async def privacy_policy() -> FileResponse:
    path = BASE_DIR / "content" / "privacy_policy.html"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Kebijakan privasi belum tersedia.")
    return FileResponse(path, media_type="text/html; charset=utf-8")
