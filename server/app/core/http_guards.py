from __future__ import annotations

import time
from collections import deque

from fastapi import Request
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint
from starlette.responses import JSONResponse, Response

from app.core.config import settings
from app.core.errors import error_payload


class SlidingWindowLimiter:
    """In-memory sliding window limiter (satu proses uvicorn).

    Cukup untuk satu container. Kalau nanti dijalankan multi-worker, ganti
    penyimpanan ke Redis.
    """

    def __init__(self) -> None:
        self._hits: dict[tuple[str, str], deque[float]] = {}

    def hit(self, scope: str, key: str, limit: int, window: float = 60.0) -> float | None:
        """Return None when allowed, otherwise seconds until the next slot."""
        now = time.monotonic()
        bucket = self._hits.setdefault((scope, key), deque())
        cutoff = now - window
        while bucket and bucket[0] <= cutoff:
            bucket.popleft()
        if len(bucket) >= limit:
            return max(0.0, window - (now - bucket[0]))
        bucket.append(now)
        return None

    def reset(self) -> None:
        self._hits.clear()


limiter = SlidingWindowLimiter()


def client_ip(request: Request) -> str:
    """Ambil IP asli di balik Cloudflare quick tunnel / reverse proxy."""
    cf = request.headers.get("cf-connecting-ip")
    if cf:
        return cf.strip()
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _rule_for(path: str) -> tuple[str, int] | None:
    if not settings.rate_limit_enabled:
        return None
    if path.startswith("/api/v1/auth/register"):
        return "auth-register", settings.rate_limit_register_per_minute
    if path.startswith("/api/v1/auth/google/complete"):
        return "auth-google-complete", settings.rate_limit_register_per_minute
    if path in ("/api/v1/auth/login", "/api/v1/auth/google"):
        return "auth-login", settings.rate_limit_auth_per_minute
    if path.startswith("/api/v1/auth/"):
        return "auth", settings.rate_limit_auth_per_minute
    if path.startswith("/api/v1/scans/analyze"):
        return "scan", settings.rate_limit_scan_per_minute
    if path.startswith("/api/v1/barcodes/"):
        return "barcode", settings.rate_limit_barcode_per_minute
    if path.startswith("/api/v1/support"):
        return "support", settings.rate_limit_support_per_minute
    if path.startswith("/api/v1/"):
        return "api", settings.rate_limit_default_per_minute
    return None


class RateLimitMiddleware(BaseHTTPMiddleware):
    async def dispatch(
        self, request: Request, call_next: RequestResponseEndpoint
    ) -> Response:
        rule = _rule_for(request.url.path)
        if rule is not None:
            scope, limit = rule
            retry_after = limiter.hit(scope, client_ip(request), limit)
            if retry_after is not None:
                return JSONResponse(
                    status_code=429,
                    headers={"Retry-After": str(max(1, int(retry_after + 0.999)))},
                    content=error_payload(
                        "RATE_LIMITED",
                        "Terlalu banyak permintaan. Coba lagi sebentar.",
                    ),
                )
        return await call_next(request)


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    async def dispatch(
        self, request: Request, call_next: RequestResponseEndpoint
    ) -> Response:
        response = await call_next(request)
        response.headers.setdefault("X-Content-Type-Options", "nosniff")
        response.headers.setdefault("X-Frame-Options", "DENY")
        response.headers.setdefault("Referrer-Policy", "no-referrer")
        response.headers.setdefault("Permissions-Policy", "geolocation=(), camera=()")
        if request.url.path.startswith("/api/"):
            response.headers.setdefault("Cache-Control", "no-store")
        return response
