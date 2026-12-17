"""Unduh semua data mentah EarthGoGreen ke ``data/raw``.

Sumber:
* e-Bank Sampah DLH DKI Jakarta (JSON, koordinat resmi)
* Satu Data Jakarta / data.go.id (CSV registri resmi)
* Green DLH Kota Tangerang (ArcGIS JSON)
* OpenStreetMap Overpass (JSON, titik komunitas)
* SIPSN Kementerian Lingkungan Hidup (ekspor HTML-for-Excel)

Contoh:
    server\\.venv\\Scripts\\python.exe scripts\\fetch_raw_data.py
    server\\.venv\\Scripts\\python.exe scripts\\fetch_raw_data.py --only sipsn
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
import time
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

import httpx

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "data" / "raw"
MANIFEST = RAW_DIR / "manifest.json"
USER_AGENT = "EarthGoGreen/1.3 (raw data fetch; +https://earthgogreen.app)"

JAKARTA_CSV_URL = (
    "https://satudata.jakarta.go.id/backend/restapi/v1/datasets/export/"
    "396211b1b34201c2894b2bb30905e171/data-lokasi-bank-sampah.csv"
)
EBANK_API_URL = "https://banksampah.jakarta.go.id/api/web/index"
TANGERANG_QUERY_URL = (
    "https://maps.tangerangkota.go.id/arcgis/rest/services/DLH/"
    "bank_sampah_dlh_pt_view/MapServer/0/query"
)
TANGERANG_PARAMS = {
    "where": "1=1",
    "outFields": "*",
    "returnGeometry": "true",
    "outSR": "4326",
    "resultRecordCount": "1000",
    "f": "json",
}
SIPSN_EXPORT_URL = "https://sampahnasional.kemenlh.go.id/export/statistik-pengelolaan-sampah"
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


def _request(
    client: httpx.Client,
    url: str,
    *,
    params: dict[str, str] | None = None,
    data: dict[str, str] | None = None,
) -> bytes:
    last_error: Exception | None = None
    for attempt in range(3):
        try:
            if data is None:
                response = client.get(url, params=params, timeout=90)
            else:
                response = client.post(url, data=data, timeout=90)
            if response.status_code < 500:
                response.raise_for_status()
                return response.content
            last_error = httpx.HTTPStatusError(
                f"HTTP {response.status_code}", request=response.request, response=response
            )
        except (httpx.HTTPError, OSError) as exc:
            last_error = exc
        time.sleep(2 * (attempt + 1))
    raise last_error or RuntimeError(f"Gagal mengunduh {url}")


def _atomic_write(path: Path, payload: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(path.suffix + ".tmp")
    temp.write_bytes(payload)
    temp.replace(path)


def _sha256(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def _load_manifest() -> dict[str, Any]:
    if not MANIFEST.exists():
        return {"files": {}}
    try:
        data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {"files": {}}
    if not isinstance(data, dict):
        return {"files": {}}
    files = data.get("files")
    if not isinstance(files, dict):
        data["files"] = {}
    return data


def _record(
    manifest: dict[str, Any],
    filename: str,
    url: str,
    payload: bytes | None,
    *,
    status: str,
    note: str | None = None,
) -> None:
    entry: dict[str, Any] = {
        "url": url,
        "status": status,
        "fetched_at": datetime.now(UTC).isoformat(),
    }
    if payload is not None:
        entry["bytes"] = len(payload)
        entry["sha256"] = _sha256(payload)
        entry["path"] = f"data/raw/{filename}"
    if note:
        entry["note"] = note
    manifest["files"][filename] = entry


def _fetch_banks(client: httpx.Client, manifest: dict[str, Any]) -> bool:
    ok = True
    jobs = [
        ("ebank_jakarta.json", EBANK_API_URL, None),
        ("satudata_jakarta_bank_sampah.csv", JAKARTA_CSV_URL, None),
        ("green_tangerang_bank_sampah.json", TANGERANG_QUERY_URL, TANGERANG_PARAMS),
    ]
    for filename, url, params in jobs:
        try:
            payload = _request(client, url, params=params)
            if filename.endswith(".json"):
                json.loads(payload)  # validasi sebelum menimpa file lama
            _atomic_write(RAW_DIR / filename, payload)
            _record(manifest, filename, url, payload, status="ok")
            print(f"OK   {filename} ({len(payload):,} byte)")
        except (httpx.HTTPError, OSError, ValueError) as exc:  # pragma: no cover - network
            ok = False
            _record(manifest, filename, url, None, status="failed", note=str(exc)[:200])
            print(f"FAIL {filename}: {exc}", file=sys.stderr)

    osm_payload: bytes | None = None
    osm_url = OVERPASS_URLS[0]
    for url in OVERPASS_URLS:
        try:
            payload = _request(client, url, data={"data": OVERPASS_QUERY})
            parsed = json.loads(payload)
            if not isinstance(parsed.get("elements"), list):
                raise TypeError("respons Overpass tidak berisi elements")
            osm_payload = payload
            osm_url = url
            break
        except (httpx.HTTPError, OSError, ValueError, TypeError) as exc:  # pragma: no cover
            print(f"WARN Overpass {url}: {exc}", file=sys.stderr)
    if osm_payload is not None:
        _atomic_write(RAW_DIR / "osm_bank_sampah.json", osm_payload)
        _record(manifest, "osm_bank_sampah.json", osm_url, osm_payload, status="ok")
        print(f"OK   osm_bank_sampah.json ({len(osm_payload):,} byte)")
    else:
        _record(
            manifest,
            "osm_bank_sampah.json",
            osm_url,
            None,
            status="failed",
            note="semua endpoint Overpass gagal; snapshot lama dipertahankan",
        )
        print("WARN OSM gagal; build akan mempertahankan titik OSM snapshot lama.", file=sys.stderr)
    return ok


def _fetch_sipsn(client: httpx.Client, manifest: dict[str, Any]) -> bool:
    filename = "sipsn_statistik_pengelolaan_sampah.html"
    try:
        payload = _request(client, SIPSN_EXPORT_URL)
        if b"<table" not in payload:
            raise ValueError("ekspor SIPSN bukan HTML tabel")
        _atomic_write(RAW_DIR / filename, payload)
        _record(manifest, filename, SIPSN_EXPORT_URL, payload, status="ok")
        print(f"OK   {filename} ({len(payload):,} byte)")
        return True
    except (httpx.HTTPError, OSError, ValueError) as exc:  # pragma: no cover - network
        _record(manifest, filename, SIPSN_EXPORT_URL, None, status="failed", note=str(exc)[:200])
        print(f"FAIL {filename}: {exc}", file=sys.stderr)
        return False


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--only",
        choices=("all", "banks", "sipsn"),
        default="all",
        help="Batasi sumber yang diunduh.",
    )
    args = parser.parse_args()

    RAW_DIR.mkdir(parents=True, exist_ok=True)
    manifest = _load_manifest()
    manifest["last_run"] = datetime.now(UTC).isoformat()
    ok = True
    with httpx.Client(
        headers={"User-Agent": USER_AGENT},
        follow_redirects=True,
        trust_env=False,  # proxy Windows yang rusak tidak boleh ikut campur
    ) as client:
        if args.only in ("all", "banks"):
            ok = _fetch_banks(client, manifest) and ok
        if args.only in ("all", "sipsn"):
            ok = _fetch_sipsn(client, manifest) and ok

    _atomic_write(
        MANIFEST,
        json.dumps(manifest, ensure_ascii=False, indent=2).encode("utf-8"),
    )
    print(f"Manifest: {MANIFEST}")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
