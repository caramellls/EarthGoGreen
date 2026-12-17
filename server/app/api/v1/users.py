from __future__ import annotations

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, File, UploadFile
from fastapi.responses import FileResponse
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_current_user
from app.api.serializers import user_out
from app.core.config import settings
from app.core.errors import AppError
from app.db.session import get_db
from app.models.user import User
from app.schemas.auth import Message, UpdateUserRequest, UserOut
from app.services.account import purge_account
from app.services.storage import delete_avatar, save_avatar

router = APIRouter(prefix="/users", tags=["users"])


@router.patch("/me", response_model=UserOut)
async def update_me(
    payload: UpdateUserRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UserOut:
    if payload.name is not None:
        user.name = payload.name.strip()
    if payload.locale is not None:
        user.locale = payload.locale
    await db.commit()
    await db.refresh(user)
    return user_out(user)


@router.post("/me/avatar", response_model=UserOut)
async def upload_avatar(
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> UserOut:
    data = await file.read()
    if not data:
        raise AppError(400, "EMPTY_FILE", "File foto kosong.")
    if len(data) > settings.max_avatar_mb * 1024 * 1024:
        raise AppError(413, "AVATAR_TOO_LARGE", "Ukuran foto maksimal 2 MB.")

    old_filename = user.avatar_path
    filename = save_avatar(data, user.id)
    user.avatar_path = filename
    user.avatar_updated_at = datetime.now(UTC)
    await db.commit()
    await db.refresh(user)
    if old_filename and old_filename != filename:
        delete_avatar(old_filename)
    return user_out(user)


@router.get("/me/avatar")
async def get_avatar(user: User = Depends(get_current_user)) -> FileResponse:
    if not user.avatar_path:
        raise AppError(404, "AVATAR_NOT_FOUND", "Foto profil belum diatur.")
    path = settings.avatar_dir / user.avatar_path
    if not path.exists():
        raise AppError(404, "AVATAR_NOT_FOUND", "Foto profil tidak ditemukan.")
    return FileResponse(
        path, media_type="image/jpeg", headers={"Cache-Control": "private, max-age=300"}
    )


@router.delete("/me/avatar", response_model=Message)
async def remove_avatar(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Message:
    delete_avatar(user.avatar_path)
    user.avatar_path = None
    user.avatar_updated_at = None
    await db.commit()
    return Message(message="Foto profil dihapus.")


@router.delete("/me", response_model=Message)
async def delete_me(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Message:
    await purge_account(db, user)
    return Message(message="Akun dan data berhasil dihapus.")
