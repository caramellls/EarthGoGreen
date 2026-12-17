from __future__ import annotations

import os
import re
import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Request
from pydantic import BaseModel, Field

from app.core.config import settings
from app.core.errors import AppError
from app.core.http_guards import client_ip

router = APIRouter(prefix="/support", tags=["support"])

EMAIL_RE = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$")


class SupportTicketIn(BaseModel):
    email: str = Field(min_length=5, max_length=120)
    description: str = Field(min_length=1, max_length=4000)
    locale: str = Field(default="id", max_length=8)
    app_version: str = Field(default="", max_length=32)
    platform: str = Field(default="", max_length=64)


@router.post("", status_code=201)
async def submit_support_ticket(
    payload: SupportTicketIn,
    request: Request,
) -> dict[str, str]:
    """Simpan keluhan/bantuan pengguna sebagai file .txt di folder help."""
    email = payload.email.strip()
    description = payload.description.strip()
    if not EMAIL_RE.fullmatch(email):
        raise AppError(400, "INVALID_EMAIL", "Format email tidak valid.")
    if len(description) < 10:
        raise AppError(
            400, "DESCRIPTION_TOO_SHORT", "Deskripsi minimal 10 karakter."
        )
    if len(description) > 4000:
        raise AppError(400, "DESCRIPTION_TOO_LONG", "Deskripsi maksimal 4000 karakter.")

    now = datetime.now(UTC)
    ticket_id = f"{now:%Y%m%d-%H%M%S}-{uuid.uuid4().hex[:8]}"
    folder = settings.help_dir
    folder.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(folder, 0o700)
    except OSError:
        pass

    locale = payload.locale.strip()[:8] or "id"
    app_version = payload.app_version.strip()[:32] or "-"
    platform = payload.platform.strip()[:64] or "-"
    user_agent = (request.headers.get("user-agent") or "-")[:200]
    ip = client_ip(request)

    content = "\n".join(
        [
            "EarthGoGreen - Laporan Bantuan Pengguna",
            f"ID Tiket  : {ticket_id}",
            f"Diterima  : {now:%Y-%m-%d %H:%M:%S} UTC",
            f"Email     : {email}",
            f"Bahasa    : {locale}",
            f"Versi App : {app_version}",
            f"Platform  : {platform}",
            f"IP        : {ip}",
            f"User-Agent: {user_agent}",
            "-" * 60,
            "Deskripsi:",
            description,
            "",
        ]
    )
    target = folder / f"{ticket_id}.txt"
    target.write_text(content, encoding="utf-8")
    try:
        os.chmod(target, 0o600)
    except OSError:
        pass

    return {"status": "received", "ticket_id": ticket_id}
