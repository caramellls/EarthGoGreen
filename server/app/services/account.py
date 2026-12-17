from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.scan import Scan
from app.models.user import User
from app.services.storage import delete_avatar, delete_scan_image


async def purge_account(db: AsyncSession, user: User) -> None:
    """Hapus akun beserta foto scan dan avatar miliknya."""
    image_paths = (
        await db.scalars(select(Scan.image_path).where(Scan.user_id == user.id))
    ).all()
    for path in image_paths:
        delete_scan_image(path)
    delete_avatar(user.avatar_path)
    # FK `ondelete=CASCADE` aktif (PRAGMA foreign_keys=ON) untuk scans,
    # scan_ideas, refresh_tokens, points, notifikasi, dan tantangan.
    await db.delete(user)
    await db.commit()
