from __future__ import annotations

from fastapi import APIRouter, Depends

from app.api.deps import get_current_user
from app.core.errors import AppError
from app.models.user import User
from app.services import provinces

router = APIRouter(prefix="/provinces", tags=["provinces"])


@router.get("")
async def list_provinces(_: User = Depends(get_current_user)) -> dict:
    return {"data": provinces.overview()}


@router.get("/{name}")
async def province_detail(
    name: str,
    _: User = Depends(get_current_user),
) -> dict:
    row = provinces.find_province(name)
    if row is None:
        raise AppError(404, "NOT_FOUND", "Data provinsi tidak ditemukan.")
    return {"data": row}
