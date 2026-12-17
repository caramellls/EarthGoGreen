from __future__ import annotations

import math
from collections import Counter
from datetime import UTC, datetime, timedelta

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_current_user
from app.api.serializers import bank_out
from app.core.errors import AppError
from app.db.session import get_db
from app.models.bank import BankReport, BankSampah, ScrapeRun
from app.models.user import User
from app.schemas.bank import BankReportIn, BankSourceOut

router = APIRouter(prefix="/bank-sampah", tags=["bank-sampah"])

SOURCE_META: dict[str, tuple[str, bool, str | None]] = {
    "satudata_jakarta": (
        "Satu Data Jakarta (data.go.id)",
        True,
        "https://data.go.id/dataset/dataset/data-lokasi-bank-sampah",
    ),
    "ebank_jakarta": (
        "e-Bank Sampah DLH DKI Jakarta",
        True,
        "https://banksampah.jakarta.go.id/",
    ),
    "green_tangerang": (
        "Green DLH Kota Tangerang",
        True,
        "https://green.tangerangkota.go.id/",
    ),
    "osm": (
        "OpenStreetMap",
        False,
        "https://www.openstreetmap.org/",
    ),
}


def _distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    radius = 6371.0
    dlat = math.radians(lat2 - lat1)
    dlon = math.radians(lon2 - lon1)
    a = (
        math.sin(dlat / 2) ** 2
        + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(dlon / 2) ** 2
    )
    return radius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _matches_query(bank: BankSampah, query: str) -> bool:
    haystack = " ".join(
        filter(
            None,
            [
                bank.name,
                bank.address,
                bank.city,
                bank.province,
                bank.kelurahan,
                bank.kecamatan,
            ],
        )
    ).lower()
    return all(term in haystack for term in query.lower().split())


@router.get("/sources")
async def list_sources(
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    rows = (await db.execute(select(BankSampah.source, BankSampah.verification))).all()
    counts = Counter(source for source, _verification in rows)
    official = sum(count for source, count in counts.items() if SOURCE_META.get(source, ("", False, None))[1])
    last_run = await db.scalar(select(ScrapeRun).order_by(ScrapeRun.started_at.desc()).limit(1))
    sources = [
        BankSourceOut(
            key=source,
            label=SOURCE_META.get(source, (source, False, None))[0],
            count=count,
            official=SOURCE_META.get(source, ("", False, None))[1],
            url=SOURCE_META.get(source, ("", False, None))[2],
        )
        for source, count in counts.most_common()
    ]
    return {
        "data": [source.model_dump() for source in sources],
        "meta": {
            "total": len(rows),
            "official": official,
            "community": len(rows) - official,
            "last_sync": last_run.finished_at.isoformat() if last_run and last_run.finished_at else None,
        },
    }


@router.get("")
async def list_banks(
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    lat: float | None = Query(default=None),
    lng: float | None = Query(default=None),
    radius_km: float = Query(default=50, ge=1, le=200),
    q: str | None = Query(default=None),
    city: str | None = Query(default=None),
    province: str | None = Query(default=None),
    bank_type: str | None = Query(default=None),
    status: str = Query(default="active", pattern="^(active|inactive|all)$"),
    limit: int = Query(default=30, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
) -> dict:
    banks = (await db.scalars(select(BankSampah))).all()
    has_coordinates = lat is not None and lng is not None
    results: list[tuple[BankSampah, float | None]] = []
    for bank in banks:
        if status != "all" and (bank.status or "active") != status:
            continue
        if city and city.lower() not in (bank.city or "").lower():
            continue
        if province and province.lower() not in (bank.province or "").lower():
            continue
        if bank_type and bank_type.lower() != (bank.bank_type or "").lower():
            continue
        if q and not _matches_query(bank, q):
            continue
        distance = None
        if has_coordinates:
            if bank.latitude is None or bank.longitude is None:
                # A nearest-first list must not include points without coordinates.
                continue
            distance = _distance_km(
                lat, lng, float(bank.latitude), float(bank.longitude)  # type: ignore[arg-type]
            )
            if distance > radius_km:
                continue
        results.append((bank, distance))

    if has_coordinates:
        results.sort(key=lambda item: (item[1] if item[1] is not None else 99999, item[0].name))
    else:
        results.sort(key=lambda item: (not item[0].is_verified, item[0].province or "", item[0].name))

    total = len(results)
    page = results[offset : offset + limit]
    return {
        "data": [bank_out(bank, distance) for bank, distance in page],
        "meta": {"total": total, "limit": limit, "offset": offset},
    }


@router.get("/{bank_id}")
async def get_bank(
    bank_id: str,
    _: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    bank = await db.get(BankSampah, bank_id)
    if not bank:
        raise AppError(404, "NOT_FOUND", "Bank sampah tidak ditemukan.")
    return {"data": bank_out(bank)}


@router.post("/{bank_id}/report")
async def report_bank(
    bank_id: str,
    payload: BankReportIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    bank = await db.get(BankSampah, bank_id)
    if not bank:
        raise AppError(404, "NOT_FOUND", "Bank sampah tidak ditemukan.")
    last_day = datetime.now(UTC) - timedelta(days=1)
    recent = await db.scalar(
        select(BankReport.id).where(
            BankReport.bank_id == bank_id,
            BankReport.user_id == user.id,
            BankReport.created_at >= last_day,
        )
    )
    if recent:
        raise AppError(
            429,
            "REPORT_LIMIT",
            "Laporan untuk lokasi ini sudah dikirim hari ini. Terima kasih!",
        )
    db.add(
        BankReport(
            bank_id=bank_id,
            user_id=user.id,
            reason=payload.reason,
            note=payload.note,
            latitude=payload.latitude,
            longitude=payload.longitude,
        )
    )
    await db.commit()
    return {
        "message": "Laporan diterima. Data akan diperiksa sebelum diperbarui.",
        "data": {"bank_id": bank_id, "status": "open"},
    }
