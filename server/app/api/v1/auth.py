from __future__ import annotations

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Request
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_current_user
from app.api.serializers import user_out
from app.core.errors import AppError
from app.core.security import (
    create_access_token,
    create_google_signup_token,
    decode_google_signup_token,
    hash_password,
    hash_token,
    new_refresh_token,
    verify_google_token,
    verify_password,
)
from app.db.session import get_db
from app.models.user import RefreshToken, User
from app.schemas.auth import (
    AuthResponse,
    GoogleLoginRequest,
    GoogleSignupCompleteRequest,
    GoogleSignupRequired,
    LoginRequest,
    Message,
    RefreshRequest,
    RegisterRequest,
    TokenPair,
    UserOut,
)

router = APIRouter(prefix="/auth", tags=["auth"])


def _ensure_utc(value: datetime) -> datetime:
    return value if value.tzinfo else value.replace(tzinfo=UTC)


async def _issue_tokens(db: AsyncSession, user: User) -> TokenPair:
    access = create_access_token(user.id)
    raw_refresh, refresh_hash, expires_at = new_refresh_token()
    db.add(
        RefreshToken(
            user_id=user.id,
            token_hash=refresh_hash,
            expires_at=expires_at,
        )
    )
    await db.commit()
    return TokenPair(access_token=access, refresh_token=raw_refresh)


@router.post("/register", response_model=AuthResponse, status_code=201)
async def register(payload: RegisterRequest, db: AsyncSession = Depends(get_db)) -> AuthResponse:
    email = payload.email.lower().strip()
    existing = await db.scalar(select(User).where(User.email == email))
    if existing:
        raise AppError(409, "EMAIL_ALREADY_EXISTS", "Email sudah terdaftar.")

    user = User(
        email=email,
        name=payload.name.strip(),
        password_hash=hash_password(payload.password),
        locale="id",
    )
    db.add(user)
    await db.flush()
    tokens = await _issue_tokens(db, user)
    await db.refresh(user)
    return AuthResponse(
        access_token=tokens.access_token,
        refresh_token=tokens.refresh_token,
        user=user_out(user),
    )


@router.post("/login", response_model=AuthResponse)
async def login(payload: LoginRequest, db: AsyncSession = Depends(get_db)) -> AuthResponse:
    email = payload.email.lower().strip()
    user = await db.scalar(select(User).where(User.email == email))
    if (
        not user
        or not user.password_hash
        or not verify_password(payload.password, user.password_hash)
    ):
        raise AppError(401, "INVALID_CREDENTIALS", "Email atau kata sandi salah.")
    if not user.is_active:
        raise AppError(403, "USER_INACTIVE", "Akun ini sedang tidak aktif.")
    tokens = await _issue_tokens(db, user)
    return AuthResponse(
        access_token=tokens.access_token,
        refresh_token=tokens.refresh_token,
        user=user_out(user),
    )


def _locale_from_request(request: Request) -> str:
    return "en" if request.headers.get("accept-language", "").lower().startswith("en") else "id"


@router.post("/google", response_model=AuthResponse | GoogleSignupRequired)
async def google_login(
    payload: GoogleLoginRequest,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse | GoogleSignupRequired:
    try:
        data = verify_google_token(payload.id_token)
    except ValueError as exc:
        raise AppError(401, "INVALID_GOOGLE_TOKEN", str(exc)) from exc

    google_sub = str(data.get("sub") or "")
    email = str(data.get("email") or "").lower()
    if not google_sub or not email or not data.get("email_verified", False):
        raise AppError(401, "INVALID_GOOGLE_TOKEN", "Akun Google belum terverifikasi.")

    name = str(data.get("name") or email.split("@")[0]).strip()[:80]
    picture = data.get("picture")

    user = await db.scalar(select(User).where(User.google_sub == google_sub))
    if not user:
        user = await db.scalar(select(User).where(User.email == email))

    if user is None:
        # No account yet: hand the client a short-lived proof token so the app
        # can collect a password on the signup form without resending the
        # Google ID token.
        return GoogleSignupRequired(
            signup_token=create_google_signup_token(google_sub, email, name),
            email=email,
            name=name,
            picture=str(picture) if picture else None,
        )

    if not user.is_active:
        raise AppError(403, "USER_INACTIVE", "Akun ini sedang tidak aktif.")
    if user.google_sub != google_sub:
        user.google_sub = google_sub
    if not user.name:
        user.name = name

    tokens = await _issue_tokens(db, user)
    return AuthResponse(
        access_token=tokens.access_token,
        refresh_token=tokens.refresh_token,
        user=user_out(user),
    )


@router.post("/google/complete", response_model=AuthResponse, status_code=201)
async def google_complete_signup(
    payload: GoogleSignupCompleteRequest,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse:
    try:
        data = decode_google_signup_token(payload.signup_token)
    except ValueError as exc:
        raise AppError(401, "INVALID_SIGNUP_TOKEN", str(exc)) from exc

    email = str(data.get("email") or "").lower()
    google_sub = str(data.get("sub") or "")
    if not email or not google_sub:
        raise AppError(401, "INVALID_SIGNUP_TOKEN", "Token pendaftaran Google tidak lengkap.")

    existing = await db.scalar(select(User).where(User.email == email))
    if existing is not None:
        # Race with a registration that landed during the form. Link Google
        # and sign in rather than creating a duplicate.
        if not existing.is_active:
            raise AppError(403, "USER_INACTIVE", "Akun ini sedang tidak aktif.")
        if not existing.google_sub:
            existing.google_sub = google_sub
        tokens = await _issue_tokens(db, existing)
        return AuthResponse(
            access_token=tokens.access_token,
            refresh_token=tokens.refresh_token,
            user=user_out(existing),
        )

    user = User(
        email=email,
        name=payload.name.strip(),
        password_hash=hash_password(payload.password),
        google_sub=google_sub,
        locale=_locale_from_request(request),
    )
    db.add(user)
    await db.flush()
    tokens = await _issue_tokens(db, user)
    return AuthResponse(
        access_token=tokens.access_token,
        refresh_token=tokens.refresh_token,
        user=user_out(user),
    )


@router.post("/refresh", response_model=TokenPair)
async def refresh(payload: RefreshRequest, db: AsyncSession = Depends(get_db)) -> TokenPair:
    token = await db.scalar(
        select(RefreshToken).where(RefreshToken.token_hash == hash_token(payload.refresh_token))
    )
    if (
        not token
        or token.revoked_at is not None
        or _ensure_utc(token.expires_at) < datetime.now(UTC)
    ):
        raise AppError(401, "INVALID_REFRESH_TOKEN", "Refresh token tidak valid atau kedaluwarsa.")
    token.revoked_at = datetime.now(UTC)
    user = await db.get(User, token.user_id)
    if not user or not user.is_active:
        raise AppError(401, "USER_NOT_FOUND", "Pengguna tidak ditemukan.")
    tokens = await _issue_tokens(db, user)
    return tokens


@router.post("/logout", response_model=Message)
async def logout(payload: RefreshRequest, db: AsyncSession = Depends(get_db)) -> Message:
    token = await db.scalar(
        select(RefreshToken).where(RefreshToken.token_hash == hash_token(payload.refresh_token))
    )
    if token and token.revoked_at is None:
        token.revoked_at = datetime.now(UTC)
        await db.commit()
    return Message(message="Berhasil keluar.")


@router.get("/me", response_model=UserOut)
async def me(user: User = Depends(get_current_user)) -> UserOut:
    return user_out(user)
