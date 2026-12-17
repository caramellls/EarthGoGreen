"""Waste-bank location aggregation.

The app does not rely on one API that covers all of Jabodetabek. Instead it
combines the sources that publish usable data today:

* ``satudata_jakarta`` - official DKI Jakarta registry exported by data.go.id.
* ``ebank_jakarta`` - official DLH Jakarta map points with coordinates.
* ``green_tangerang`` - official Bank Sampah layer from the Tangerang ArcGIS.
* ``osm`` - community-mapped points, kept clearly marked as unverified.

Each source is normalised, deduplicated and merged into ``bank_sampah``. A
snapshot is written so a fresh installation still has data without network.
"""

from __future__ import annotations

import asyncio
import csv
import hashlib
import io
import json
import math
import re
import unicodedata
from dataclasses import dataclass, field
from datetime import UTC, datetime
from difflib import SequenceMatcher
from pathlib import Path
from typing import Any

import httpx
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.bank import BankSampah, ScrapeRun

JAKARTA_CSV_URL = (
    "https://satudata.jakarta.go.id/backend/restapi/v1/datasets/export/"
    "396211b1b34201c2894b2bb30905e171/data-lokasi-bank-sampah.csv"
)
JAKARTA_DATASET_URL = "https://data.go.id/dataset/dataset/data-lokasi-bank-sampah"
EBANK_API_URL = "https://banksampah.jakarta.go.id/api/web/index"
EBANK_PAGE_URL = "https://banksampah.jakarta.go.id/"
TANGERANG_QUERY_URL = (
    "https://maps.tangerangkota.go.id/arcgis/rest/services/DLH/"
    "bank_sampah_dlh_pt_view/MapServer/0/query"
)
TANGERANG_PAGE_URL = (
    "https://maps.tangerangkota.go.id/portal/apps/webappviewer/index.html"
    "?id=f354a97a3d5644d48c24b0d396c08396"
)
OVERPASS_URLS = (
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
)
OVERPASS_QUERY = """
[out:json][timeout:90];
nwr["name"~"bank sampah",i](-11,95,6,141);
out center tags 3000;
"""
SNAPSHOT_PATH = Path(__file__).resolve().parents[1] / "data" / "bank_sampah_snapshot.json"
USER_AGENT = "EarthGoGreen/1.3 (waste-bank location sync; +https://earthgogreen.app)"

OFFICIAL_SOURCES = {"satudata_jakarta", "ebank_jakarta", "green_tangerang"}
ALL_SYNC_SOURCES = OFFICIAL_SOURCES | {"osm"}


@dataclass
class SyncStats:
    found: int = 0
    upserted: int = 0
    removed: int = 0
    errors: list[str] = field(default_factory=list)
    per_source: dict[str, int] = field(default_factory=dict)

    def as_dict(self) -> dict[str, Any]:
        return {
            "found": self.found,
            "upserted": self.upserted,
            "removed": self.removed,
            "errors": self.errors,
            "per_source": self.per_source,
        }


def _clean(value: Any) -> str:
    if value is None:
        return ""
    text = unicodedata.normalize("NFKC", str(value))
    text = text.replace("\u2013", "-").replace("\u2014", "-")
    return re.sub(r"\s+", " ", text).strip()


def _norm(value: Any) -> str:
    text = _clean(value).lower()
    text = re.sub(r"[^a-z0-9]+", " ", text)
    return re.sub(r"\s+", " ", text).strip()


def _title(value: Any) -> str:
    text = _clean(value)
    if not text:
        return ""
    if text.isupper():
        return text.title()
    return text


def _float(value: Any) -> float | None:
    text = _clean(value).replace(",", ".")
    try:
        return float(text)
    except (TypeError, ValueError):
        return None


def _normalise_city(value: Any) -> str:
    text = _title(value)
    low = text.lower()
    if "kep" in low and "seribu" in low:
        return "Kabupaten Kepulauan Seribu"
    for name in (
        "Jakarta Selatan",
        "Jakarta Timur",
        "Jakarta Pusat",
        "Jakarta Barat",
        "Jakarta Utara",
    ):
        if name.lower() in low:
            return name
    return text.replace("Kota Adm. ", "").replace("Kab. Adm. ", "").strip()


def _is_active(value: Any) -> bool:
    return _clean(value).lower() == "aktif"


def _haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    radius = 6371.0
    dlat = math.radians(lat2 - lat1)
    dlon = math.radians(lon2 - lon1)
    a = (
        math.sin(dlat / 2) ** 2
        + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(dlon / 2) ** 2
    )
    return radius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _stable_id(*parts: str) -> str:
    digest = hashlib.sha1("|".join(parts).encode("utf-8")).hexdigest()
    return digest[:20]


async def _fetch(client: httpx.AsyncClient, url: str, *, params: dict | None = None) -> httpx.Response:
    last_error: Exception | None = None
    for attempt in range(3):
        try:
            response = await client.get(url, params=params, timeout=75, follow_redirects=True)
            if response.status_code < 500:
                response.raise_for_status()
                return response
            last_error = httpx.HTTPStatusError(
                f"HTTP {response.status_code}", request=response.request, response=response
            )
        except (httpx.HTTPError, OSError) as exc:  # pragma: no cover - network dependent
            last_error = exc
        await asyncio.sleep(1.5 * (attempt + 1))
    raise last_error or RuntimeError(f"Gagal mengunduh {url}")


def _jakarta_registry(rows: list[dict[str, str]]) -> list[dict[str, Any]]:
    """Active, unique rows from the 9k-row DKI registry."""
    seen: set[tuple[str, str, str]] = set()
    result: list[dict[str, Any]] = []
    for row in rows:
        if not _is_active(row.get("status_kegiatan")):
            continue
        name = _clean(row.get("nama_bank_sampah"))
        kelurahan = _title(row.get("kelurahan"))
        if not name:
            continue
        address = _clean(row.get("alamat"))
        if address.lower() in {"n a", "n/a", "-"}:
            address = ""
        key = (_norm(name), _norm(kelurahan), _norm(address))
        if key in seen:
            continue
        seen.add(key)
        result.append(
            {
                "name": name,
                "address": address or None,
                "city": _normalise_city(row.get("wilayah")),
                "province": "DKI Jakarta",
                "kelurahan": kelurahan or None,
                "kecamatan": _title(row.get("kecamatan")) or None,
                "bank_type": _clean(row.get("keterangan")).upper() or "BSU",
                "status": "active",
                "source": "satudata_jakarta",
                "source_url": JAKARTA_DATASET_URL,
                "external_id": "satudata:" + _stable_id(name, kelurahan, address),
                "verification": "official",
                "is_verified": True,
                "latitude": None,
                "longitude": None,
                "phone": None,
                "opening_hours": None,
            }
        )
    return result


def _ebank_points(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for item in items:
        name = _clean(item.get("namaBS"))
        lat = _float(item.get("latitude"))
        lng = _float(item.get("longitude"))
        if not name or lat is None or lng is None:
            continue
        result.append(
            {
                "name": name,
                "address": None,
                "city": _normalise_city(item.get("kota")),
                "province": "DKI Jakarta",
                "kelurahan": _title(item.get("kelurahan")) or None,
                "kecamatan": _title(item.get("kecamatan")) or None,
                "bank_type": _clean(item.get("jenis")).upper() or "BSU",
                "status": "active",
                "source": "ebank_jakarta",
                "source_url": EBANK_PAGE_URL,
                "external_id": "ebank:" + _clean(item.get("id")),
                "verification": "official",
                "is_verified": True,
                "latitude": lat,
                "longitude": lng,
                "phone": None,
                "opening_hours": None,
            }
        )
    return result


def _merge_jakarta(
    registry: list[dict[str, Any]], points: list[dict[str, Any]]
) -> list[dict[str, Any]]:
    by_key = {(_norm(p["name"]), _norm(p["kelurahan"])): p for p in points}
    merged = list(points)
    for row in registry:
        match = by_key.get((_norm(row["name"]), _norm(row["kelurahan"])))
        if match is None:
            # Fuzzy fallback for spelling variants inside the same kelurahan.
            best: dict[str, Any] | None = None
            best_ratio = 0.0
            for point in points:
                if _norm(point["kelurahan"]) != _norm(row["kelurahan"]):
                    continue
                ratio = SequenceMatcher(None, _norm(row["name"]), _norm(point["name"])).ratio()
                if ratio > best_ratio:
                    best_ratio, best = ratio, point
            if best is not None and best_ratio >= 0.9:
                match = best
        if match is not None:
            if not match.get("address") and row.get("address"):
                match["address"] = row["address"]
            if not match.get("kecamatan") and row.get("kecamatan"):
                match["kecamatan"] = row["kecamatan"]
            if not match.get("city") and row.get("city"):
                match["city"] = row["city"]
            continue
        merged.append(row)
    return merged


def _tangerang_points(features: list[dict[str, Any]]) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for feature in features:
        attrs = feature.get("attributes") or {}
        geometry = feature.get("geometry") or {}
        name = _clean(attrs.get("namobj")).removesuffix(", Masyarakat").strip()
        lat = _float(attrs.get("lat")) or _float(geometry.get("y"))
        lng = _float(attrs.get("long"))
        if lng is None and geometry.get("x") is not None:
            lng = _float(geometry.get("x"))
        if not name or lat is None or lng is None:
            continue
        phone = _clean(attrs.get("telp"))
        if phone in {"0", "-"}:
            phone = ""
        result.append(
            {
                "name": name,
                "address": _clean(attrs.get("alamat")) or None,
                "city": "Kota Tangerang",
                "province": "Banten",
                "kelurahan": _title(attrs.get("wadmkd")) or None,
                "kecamatan": _title(attrs.get("wadmkc")) or None,
                "bank_type": "BSU",
                "status": "active",
                "source": "green_tangerang",
                "source_url": TANGERANG_PAGE_URL,
                "external_id": "tangerang:" + _clean(attrs.get("objectid")),
                "verification": "official",
                "is_verified": True,
                "latitude": lat,
                "longitude": lng,
                "phone": phone or None,
                "opening_hours": None,
            }
        )
    return result


def _osm_points(elements: list[dict[str, Any]]) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for element in elements:
        tags = element.get("tags") or {}
        name = _clean(tags.get("name"))
        lat = element.get("lat")
        lng = element.get("lon")
        if lat is None and element.get("center"):
            lat = element["center"].get("lat")
            lng = element["center"].get("lon")
        lat_f, lng_f = _float(lat), _float(lng)
        if not name or lat_f is None or lng_f is None:
            continue
        result.append(
            {
                "name": name,
                "address": _clean(tags.get("addr:full") or tags.get("addr:street")) or None,
                "city": _title(tags.get("addr:city")) or None,
                "province": None,
                "kelurahan": _title(tags.get("addr:suburb")) or None,
                "kecamatan": _title(tags.get("addr:district")) or None,
                "bank_type": "unknown",
                "status": "active",
                "source": "osm",
                "source_url": (
                    f"https://www.openstreetmap.org/{element.get('type', 'node')}/"
                    f"{element.get('id', '')}"
                ),
                "external_id": f"osm:{element.get('type', 'node')}:{element.get('id', '')}",
                "verification": "community",
                "is_verified": False,
                "latitude": lat_f,
                "longitude": lng_f,
                "phone": _clean(tags.get("phone")) or None,
                "opening_hours": _clean(tags.get("opening_hours")) or None,
            }
        )
    return result


def _dedupe_cross_source(rows: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Drop community points that sit on top of an official point."""
    officials = [r for r in rows if r["source"] in OFFICIAL_SOURCES]
    result = [r for r in rows if r["source"] in OFFICIAL_SOURCES]
    for row in rows:
        if row["source"] in OFFICIAL_SOURCES:
            continue
        lat, lng = row.get("latitude"), row.get("longitude")
        if lat is None or lng is None:
            continue
        duplicate = False
        for official in officials:
            olat, olng = official.get("latitude"), official.get("longitude")
            if olat is None or olng is None:
                continue
            if _haversine_km(lat, lng, olat, olng) < 0.25:
                duplicate = True
                break
        if not duplicate:
            result.append(row)
    return result


async def _load_jakarta(client: httpx.AsyncClient, stats: SyncStats) -> list[dict[str, Any]]:
    try:
        response = await _fetch(client, JAKARTA_CSV_URL)
        decoded = response.content.decode("utf-8-sig", errors="replace")
        rows = list(csv.DictReader(io.StringIO(decoded)))
        registry = _jakarta_registry(rows)
        stats.per_source["satudata_jakarta"] = len(registry)
    except Exception as exc:  # pragma: no cover - network dependent
        stats.errors.append(f"satudata_jakarta: {exc}")
        registry = []

    try:
        response = await _fetch(client, EBANK_API_URL)
        points = _ebank_points(response.json())
        stats.per_source["ebank_jakarta"] = len(points)
    except Exception as exc:  # pragma: no cover - network dependent
        stats.errors.append(f"ebank_jakarta: {exc}")
        points = []

    return _merge_jakarta(registry, points)


async def _load_tangerang(client: httpx.AsyncClient, stats: SyncStats) -> list[dict[str, Any]]:
    try:
        response = await _fetch(
            client,
            TANGERANG_QUERY_URL,
            params={
                "where": "1=1",
                "outFields": "*",
                "returnGeometry": "true",
                "outSR": "4326",
                "resultRecordCount": "1000",
                "f": "json",
            },
        )
        payload = response.json()
        features = payload.get("features") or []
        rows = _tangerang_points(features)
        stats.per_source["green_tangerang"] = len(rows)
        return rows
    except Exception as exc:  # pragma: no cover - network dependent
        stats.errors.append(f"green_tangerang: {exc}")
        return []


async def _load_osm(client: httpx.AsyncClient, stats: SyncStats) -> list[dict[str, Any]]:
    last_error: Exception | None = None
    for url in OVERPASS_URLS:
        try:
            response = await _fetch(client, url, params={"data": OVERPASS_QUERY})
            elements = (response.json().get("elements") or [])
            rows = _osm_points(elements)
            stats.per_source["osm"] = len(rows)
            return rows
        except Exception as exc:  # pragma: no cover - network dependent
            last_error = exc
    stats.errors.append(f"osm: {last_error or 'semua endpoint gagal'}")
    return []


def _row_to_snapshot(row: dict[str, Any]) -> dict[str, Any]:
    return {
        "name": row["name"],
        "address": row.get("address"),
        "city": row.get("city"),
        "province": row.get("province"),
        "kelurahan": row.get("kelurahan"),
        "kecamatan": row.get("kecamatan"),
        "latitude": row.get("latitude"),
        "longitude": row.get("longitude"),
        "phone": row.get("phone"),
        "opening_hours": row.get("opening_hours"),
        "bank_type": row.get("bank_type") or "unknown",
        "status": row.get("status") or "active",
        "verification": row.get("verification") or "unverified",
        "source": row["source"],
        "source_url": row.get("source_url"),
        "external_id": row["external_id"],
        "is_verified": bool(row.get("is_verified")),
    }


def _apply(row: dict[str, Any], bank: BankSampah, now: datetime) -> None:
    bank.name = row["name"]
    bank.address = row.get("address")
    bank.city = row.get("city")
    bank.province = row.get("province")
    bank.kelurahan = row.get("kelurahan")
    bank.kecamatan = row.get("kecamatan")
    bank.latitude = row.get("latitude")
    bank.longitude = row.get("longitude")
    bank.phone = row.get("phone")
    bank.opening_hours = row.get("opening_hours")
    bank.bank_type = row.get("bank_type") or "unknown"
    bank.status = row.get("status") or "active"
    bank.verification = row.get("verification") or "unverified"
    bank.source = row["source"]
    bank.source_url = row.get("source_url")
    bank.external_id = row["external_id"]
    bank.is_verified = bool(row.get("is_verified"))
    bank.last_verified_at = now if bank.is_verified else None
    bank.last_scraped_at = now


def _preserve_failed_sources(
    rows: list[dict[str, Any]], failed_sources: set[str]
) -> list[dict[str, Any]]:
    """Keep last-known points for sources that could not be fetched today."""
    if not failed_sources or not SNAPSHOT_PATH.exists():
        return rows
    try:
        payload = json.loads(SNAPSHOT_PATH.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return rows
    old_rows = payload.get("data") if isinstance(payload, dict) else payload
    if not isinstance(old_rows, list):
        return rows
    seen = {(row.get("source"), row.get("external_id")) for row in rows}
    preserved = [
        row
        for row in old_rows
        if isinstance(row, dict)
        and row.get("source") in failed_sources
        and (row.get("source"), row.get("external_id")) not in seen
    ]
    return rows + preserved


async def sync_banks(db: AsyncSession) -> SyncStats:
    stats = SyncStats()
    now = datetime.now(UTC)
    async with httpx.AsyncClient(headers={"User-Agent": USER_AGENT}, trust_env=False) as client:
        jakarta, tangerang, osm = await asyncio.gather(
            _load_jakarta(client, stats),
            _load_tangerang(client, stats),
            _load_osm(client, stats),
        )
    rows = _dedupe_cross_source([*jakarta, *tangerang, *osm])
    stats.found = len(rows)
    if not rows:
        stats.errors.append("Tidak ada data yang berhasil diunduh; database tidak diubah.")
        return stats

    existing = (await db.scalars(select(BankSampah))).all()
    by_source_id = {(bank.source, bank.external_id): bank for bank in existing if bank.external_id}
    by_name_city = {
        (_norm(bank.name), _norm(bank.city)): bank for bank in existing if bank.external_id is None
    }
    seen_keys: set[tuple[str, str]] = set()
    for row in rows:
        key = (row["source"], row["external_id"])
        seen_keys.add(key)
        bank = by_source_id.get(key)
        if bank is None and row["source"] in OFFICIAL_SOURCES:
            bank = by_name_city.get((_norm(row["name"]), _norm(row.get("city"))))
        if bank is None:
            bank = BankSampah(
                name=row["name"],
                source=row["source"],
                external_id=row["external_id"],
                is_verified=bool(row.get("is_verified")),
            )
            db.add(bank)
        _apply(row, bank, now)
        stats.upserted += 1

    # Remove stale rows only for sources that loaded successfully. A failed
    # source must not wipe community or official points from the last good sync.
    loaded_sources = set(stats.per_source)
    stale = [
        bank
        for bank in existing
        if (
            bank.source in loaded_sources
            and (bank.source, bank.external_id) not in seen_keys
        )
        or (bank.source in {"manual", "seed"} and bank.external_id is None)
    ]
    for bank in stale:
        await db.delete(bank)
        stats.removed += 1

    run = ScrapeRun(
        finished_at=now,
        status="success" if not stats.errors else "partial",
        cities=sorted({row.get("city") or "-" for row in rows}),
        items_found=min(stats.found, 32767),
        items_upserted=min(stats.upserted, 32767),
        error_message="; ".join(stats.errors) or None,
    )
    db.add(run)
    await db.commit()

    failed_sources = ALL_SYNC_SOURCES - set(stats.per_source)
    snapshot_rows = _preserve_failed_sources(
        [_row_to_snapshot(row) for row in rows], failed_sources
    )
    SNAPSHOT_PATH.parent.mkdir(parents=True, exist_ok=True)
    SNAPSHOT_PATH.write_text(
        json.dumps(
            {
                "generated_at": now.isoformat(),
                "sources": stats.per_source,
                "preserved_sources": sorted(failed_sources),
                "data": snapshot_rows,
            },
            ensure_ascii=False,
            indent=1,
        ),
        encoding="utf-8",
    )
    return stats


async def import_snapshot(db: AsyncSession) -> int:
    """Seed an empty database from the bundled snapshot."""
    existing = await db.scalar(select(BankSampah.id).limit(1))
    if existing or not SNAPSHOT_PATH.exists():
        return 0
    payload = json.loads(SNAPSHOT_PATH.read_text(encoding="utf-8"))
    rows = payload.get("data") if isinstance(payload, dict) else payload
    if not isinstance(rows, list):
        return 0
    now = datetime.now(UTC)
    imported = 0
    for row in rows:
        if not isinstance(row, dict) or not row.get("name") or not row.get("external_id"):
            continue
        db.add(
            BankSampah(
                name=row["name"],
                address=row.get("address"),
                city=row.get("city"),
                province=row.get("province"),
                kelurahan=row.get("kelurahan"),
                kecamatan=row.get("kecamatan"),
                latitude=row.get("latitude"),
                longitude=row.get("longitude"),
                phone=row.get("phone"),
                opening_hours=row.get("opening_hours"),
                bank_type=row.get("bank_type") or "unknown",
                status=row.get("status") or "active",
                verification=row.get("verification") or "unverified",
                source=row.get("source") or "snapshot",
                source_url=row.get("source_url"),
                external_id=row.get("external_id"),
                is_verified=bool(row.get("is_verified")),
                last_verified_at=now if row.get("is_verified") else None,
                last_scraped_at=now,
            )
        )
        imported += 1
    await db.commit()
    return imported
