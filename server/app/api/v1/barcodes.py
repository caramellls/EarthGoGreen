from __future__ import annotations

import re

from fastapi import APIRouter, Depends

from app.api.deps import get_current_user
from app.core.errors import AppError
from app.models.user import User
from app.services import barcode as barcode_service

router = APIRouter(prefix="/barcodes", tags=["barcodes"])


@router.get("/{code}")
async def lookup_barcode(
    code: str,
    _: User = Depends(get_current_user),
) -> dict:
    if not re.fullmatch(r"[\d\s-]{8,20}", code or ""):
        raise AppError(400, "INVALID_BARCODE", "Barcode harus berisi 8-14 angka.")
    return {"data": await barcode_service.lookup(code)}
