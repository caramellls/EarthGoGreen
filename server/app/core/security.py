from __future__ import annotations

import hashlib
import secrets
from datetime import UTC, datetime, timedelta
from typing import Any

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError
from google.auth.transport.requests import Request as GoogleRequest
from google.oauth2 import id_token as google_id_token

from app.core.config import settings

_hasher = PasswordHasher()


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password: str, password_hash: str) -> bool:
    try:
        return _hasher.verify(password_hash, password)
    except VerifyMismatchError:
        return False
    except Exception:
        return False


def create_access_token(user_id: str) -> str:
    now = datetime.now(UTC)
    payload: dict[str, Any] = {
        "sub": user_id,
        "type": "access",
        "iat": now,
        "exp": now + timedelta(minutes=settings.access_token_minutes),
        "jti": secrets.token_hex(8),
    }
    return jwt.encode(payload, settings.jwt_secret, algorithm=settings.jwt_algorithm)


def decode_access_token(token: str) -> dict[str, Any]:
    return jwt.decode(token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])


def new_refresh_token() -> tuple[str, str, datetime]:
    raw = secrets.token_urlsafe(48)
    return raw, hash_token(raw), datetime.now(UTC) + timedelta(days=settings.refresh_token_days)


def hash_token(raw: str) -> str:
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def create_google_signup_token(google_sub: str, email: str, name: str) -> str:
    """Short-lived proof that Google verified this email, for the signup form."""
    now = datetime.now(UTC)
    payload: dict[str, Any] = {
        "sub": google_sub,
        "email": email,
        "name": name,
        "scope": "google_signup",
        "iat": now,
        "exp": now + timedelta(minutes=15),
    }
    return jwt.encode(payload, settings.jwt_secret, algorithm=settings.jwt_algorithm)


def decode_google_signup_token(token: str) -> dict[str, Any]:
    try:
        payload = jwt.decode(token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])
    except jwt.PyJWTError as exc:
        raise ValueError("Token pendaftaran Google tidak valid atau kedaluwarsa.") from exc
    if payload.get("scope") != "google_signup":
        raise ValueError("Token bukan untuk pendaftaran Google.")
    return payload


def verify_google_token(token: str) -> dict[str, Any]:
    audiences = settings.google_client_id_list
    if not audiences:
        raise ValueError("GOOGLE_CLIENT_IDS belum dikonfigurasi")
    request = GoogleRequest()
    last_error: Exception | None = None
    for audience in audiences:
        try:
            return google_id_token.verify_oauth2_token(
                token,
                request,
                audience,
                clock_skew_in_seconds=settings.google_clock_skew_seconds,
            )
        except Exception as exc:  # noqa: BLE001 - error details vary by library version
            last_error = exc
    raise ValueError(f"Google token tidak valid: {last_error}")
