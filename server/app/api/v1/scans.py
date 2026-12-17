from __future__ import annotations

from datetime import UTC, datetime, timedelta

from fastapi import APIRouter, Depends, File, Query, UploadFile
from fastapi.responses import FileResponse
from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.api.deps import get_current_user
from app.api.serializers import scan_list_item, scan_out
from app.core.config import settings
from app.core.errors import AppError
from app.db.session import get_db
from app.models.content import Tutorial
from app.models.scan import Scan, ScanIdea
from app.models.user import User
from app.schemas.scan import ScanListResponse, ScanOut, ScanStats
from app.services.challenges import update_progress
from app.services.gemini import AIServiceError, classify_waste
from app.services.points import award_points
from app.services.storage import delete_scan_image, save_scan_image, scan_image_path

router = APIRouter(prefix="/scans", tags=["scans"])


def _today_start() -> datetime:
    now = datetime.now(UTC)
    return now.replace(hour=0, minute=0, second=0, microsecond=0)


async def _match_tutorial(db: AsyncSession, category: str, title: dict | None) -> str | None:
    tutorials = (
        await db.scalars(
            select(Tutorial).where(
                Tutorial.category == category,
                Tutorial.is_published.is_(True),
            )
        )
    ).all()
    if not tutorials:
        return None
    text = " ".join(str(value) for value in (title or {}).values() if value).lower()
    best_id: str | None = None
    best_score = 0
    for tutorial in tutorials:
        score = sum(1 for keyword in (tutorial.keywords or []) if keyword.lower() in text)
        if score > best_score:
            best_score = score
            best_id = tutorial.id
    return best_id if best_score > 0 else None


@router.post("/analyze", response_model=ScanOut)
async def analyze_scan(
    file: UploadFile = File(...),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ScanOut:
    data = await file.read()
    if not data:
        raise AppError(400, "EMPTY_FILE", "File gambar kosong.")
    if len(data) > settings.max_upload_mb * 1024 * 1024:
        raise AppError(
            413, "IMAGE_TOO_LARGE", f"Ukuran gambar maksimal {settings.max_upload_mb} MB."
        )

    # Cache: same user + same image within 30 days.
    digest_preview = __import__("hashlib").sha256(data).hexdigest()
    cached = await db.scalar(
        select(Scan)
        .options(selectinload(Scan.ideas))
        .where(
            Scan.user_id == user.id,
            Scan.image_hash == digest_preview,
            Scan.status == "completed",
            Scan.created_at >= datetime.now(UTC) - timedelta(days=30),
        )
        .order_by(Scan.created_at.desc())
        .limit(1)
    )
    if cached:
        now = datetime.now(UTC)
        new_scan = Scan(
            user_id=user.id,
            image_path=cached.image_path,
            image_hash=digest_preview,
            status="completed",
            item_name=cached.item_name,
            category=cached.category,
            confidence=cached.confidence,
            ai_reason=cached.ai_reason,
            ai_raw=cached.ai_raw,
            material=cached.material,
            detected_text=cached.detected_text,
            detections=cached.detections,
            source=cached.source,
            is_cached=True,
            completed_at=now,
        )
        db.add(new_scan)
        await db.flush()
        for idea in cached.ideas:
            db.add(
                ScanIdea(
                    scan_id=new_scan.id,
                    title=idea.title,
                    description=idea.description,
                    difficulty=idea.difficulty,
                    tools=idea.tools,
                    materials=idea.materials,
                    steps=idea.steps,
                    safety=idea.safety,
                    tutorial_id=idea.tutorial_id,
                    sort_order=idea.sort_order,
                )
            )
        await db.commit()
        await db.refresh(new_scan, attribute_names=["ideas"])
        return scan_out(new_scan, 0)

    used_today = await db.scalar(
        select(func.count(Scan.id)).where(
            Scan.user_id == user.id,
            Scan.created_at >= _today_start(),
            Scan.is_cached.is_(False),
        )
    )
    if (used_today or 0) >= settings.daily_scan_limit:
        raise AppError(
            429,
            "SCAN_QUOTA_EXCEEDED",
            "Batas scan AI hari ini tercapai. Coba mode offline atau kembali besok.",
        )

    relative_path, digest = save_scan_image(data, user.id)
    now = datetime.now(UTC)
    scan = Scan(
        user_id=user.id,
        image_path=relative_path,
        image_hash=digest,
        status="processing",
    )
    db.add(scan)
    await db.flush()

    try:
        result, source = await classify_waste(data, file.content_type or "image/jpeg")
    except AIServiceError as exc:
        scan.status = "failed"
        scan.error_message = str(exc)
        scan.completed_at = now
        await db.commit()
        raise AppError(
            503,
            "AI_UNAVAILABLE",
            "AI sedang tidak bisa diakses. Coba lagi atau gunakan mode offline.",
        ) from exc

    scan.status = "completed"
    scan.item_name = result["item"]
    scan.category = result["category"]
    scan.confidence = result["confidence"]
    scan.ai_reason = result["reason"]
    scan.ai_raw = result
    scan.material = result.get("material")
    scan.detected_text = result.get("detected_text")
    scan.detections = result.get("objects")
    scan.source = source
    scan.completed_at = now

    for index, idea in enumerate(result["ideas"]):
        tutorial_id = await _match_tutorial(db, result["category"], idea.get("title"))
        db.add(
            ScanIdea(
                scan_id=scan.id,
                title=idea["title"],
                description=idea["description"],
                difficulty=idea.get("difficulty", "mudah"),
                tools=idea.get("tools", []),
                materials=idea.get("materials", []),
                steps=idea.get("steps", []),
                safety=idea.get("safety"),
                tutorial_id=tutorial_id,
                sort_order=index,
            )
        )

    awarded = await award_points(db, user, 10, "scan", "scan", scan.id)
    if awarded:
        today = now.date()
        if user.last_scan_on == today:
            pass
        elif user.last_scan_on == today - timedelta(days=1):
            user.streak_days += 1
        else:
            user.streak_days = 1
        user.last_scan_on = today
    await update_progress(db, user, category=result["category"])
    await db.commit()
    await db.refresh(scan, attribute_names=["ideas"])
    return scan_out(scan, 10 if awarded else 0)


@router.get("", response_model=ScanListResponse)
async def list_scans(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    limit: int = Query(default=20, ge=1, le=50),
    offset: int = Query(default=0, ge=0),
    category: str | None = Query(default=None),
) -> ScanListResponse:
    filters = [Scan.user_id == user.id, Scan.status == "completed"]
    if category:
        filters.append(Scan.category == category)

    total = await db.scalar(select(func.count(Scan.id)).where(*filters)) or 0
    scans = (
        await db.scalars(
            select(Scan)
            .options(selectinload(Scan.ideas))
            .where(*filters)
            .order_by(Scan.created_at.desc())
            .offset(offset)
            .limit(limit)
        )
    ).all()
    next_cursor = str(offset + limit) if offset + limit < total else None
    return ScanListResponse(
        items=[scan_list_item(scan) for scan in scans],
        next_cursor=next_cursor,
        total=total,
    )


@router.get("/stats", response_model=ScanStats)
async def scan_stats(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ScanStats:
    total = (
        await db.scalar(
            select(func.count(Scan.id)).where(Scan.user_id == user.id, Scan.status == "completed")
        )
        or 0
    )
    rows = (
        await db.execute(
            select(Scan.category, func.count(Scan.id))
            .where(Scan.user_id == user.id, Scan.status == "completed")
            .group_by(Scan.category)
        )
    ).all()
    return ScanStats(
        total_scans=total,
        by_category={str(category): count for category, count in rows if category},
        points_balance=user.points_balance,
    )


@router.get("/{scan_id}", response_model=ScanOut)
async def get_scan(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ScanOut:
    scan = await db.scalar(
        select(Scan)
        .options(selectinload(Scan.ideas))
        .where(Scan.id == scan_id, Scan.user_id == user.id)
    )
    if not scan:
        raise AppError(404, "NOT_FOUND", "Scan tidak ditemukan.")
    return scan_out(scan)


@router.get("/{scan_id}/image")
async def get_scan_image(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> FileResponse:
    scan = await db.scalar(select(Scan).where(Scan.id == scan_id, Scan.user_id == user.id))
    if not scan:
        raise AppError(404, "NOT_FOUND", "Scan tidak ditemukan.")
    path = scan_image_path(scan.image_path)
    if not path.exists():
        raise AppError(404, "IMAGE_NOT_FOUND", "Gambar tidak ditemukan.")
    return FileResponse(
        path, media_type="image/jpeg", headers={"Cache-Control": "private, max-age=300"}
    )


@router.delete("/{scan_id}")
async def delete_scan(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    scan = await db.scalar(select(Scan).where(Scan.id == scan_id, Scan.user_id == user.id))
    if not scan:
        raise AppError(404, "NOT_FOUND", "Scan tidak ditemukan.")
    delete_scan_image(scan.image_path)
    await db.execute(delete(ScanIdea).where(ScanIdea.scan_id == scan.id))
    await db.delete(scan)
    await db.commit()
    return {"message": "Scan dihapus."}
