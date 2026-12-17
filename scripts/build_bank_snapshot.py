"""Olah data mentah di ``data/raw`` menjadi snapshot bank sampah.

Tidak ada akses jaringan di sini: hasilnya deterministik dari file mentah.
Jalankan ``scripts/fetch_raw_data.py`` lebih dulu.

    server\\.venv\\Scripts\\python.exe scripts\\build_bank_snapshot.py

Output: ``server/app/data/bank_sampah_snapshot.json``
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import sys
from collections import Counter
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "data" / "raw"
SNAPSHOT_PATH = ROOT / "server" / "app" / "data" / "bank_sampah_snapshot.json"
sys.path.insert(0, str(ROOT / "server"))

from app.services import bank_sync as bs


def _load_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8-sig"))


def _load_csv(path: Path) -> list[dict[str, str]]:
    return list(csv.DictReader(io.StringIO(path.read_text(encoding="utf-8-sig"))))


def _old_osm_rows() -> list[dict[str, Any]]:
    if not SNAPSHOT_PATH.exists():
        return []
    try:
        payload = _load_json(SNAPSHOT_PATH)
    except (OSError, ValueError):
        return []
    rows = payload.get("data") if isinstance(payload, dict) else payload
    if not isinstance(rows, list):
        return []
    return [row for row in rows if isinstance(row, dict) and row.get("source") == "osm"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--allow-missing-tangerang",
        action="store_true",
        help="Tetap lanjut bila data mentah Tangerang tidak ada.",
    )
    args = parser.parse_args()

    required = {
        "jakarta CSV": RAW_DIR / "satudata_jakarta_bank_sampah.csv",
        "e-Bank JSON": RAW_DIR / "ebank_jakarta.json",
    }
    missing = [name for name, path in required.items() if not path.exists()]
    if missing:
        print(f"Data mentah belum lengkap: {', '.join(missing)}", file=sys.stderr)
        print("Jalankan scripts/fetch_raw_data.py --only banks", file=sys.stderr)
        return 1

    registry = bs._jakarta_registry(_load_csv(required["jakarta CSV"]))
    ebank_payload = _load_json(required["e-Bank JSON"])
    ebank_items = ebank_payload.get("data") if isinstance(ebank_payload, dict) else ebank_payload
    points = bs._ebank_points(ebank_items or [])
    jakarta = bs._merge_jakarta(registry, points)

    tangerang_path = RAW_DIR / "green_tangerang_bank_sampah.json"
    tangerang: list[dict[str, Any]] = []
    if tangerang_path.exists():
        payload = _load_json(tangerang_path)
        tangerang = bs._tangerang_points(payload.get("features") or [])
    elif not args.allow_missing_tangerang:
        print(
            "Data mentah Tangerang tidak ada. Pakai --allow-missing-tangerang bila disengaja.",
            file=sys.stderr,
        )
        return 1
    else:
        print("WARN Tangerang dilewati.", file=sys.stderr)

    osm_path = RAW_DIR / "osm_bank_sampah.json"
    preserved: list[str] = []
    osm: list[dict[str, Any]] = []
    if osm_path.exists():
        payload = _load_json(osm_path)
        osm = bs._osm_points(payload.get("elements") or [])
    if not osm:
        osm = _old_osm_rows()
        if osm:
            preserved.append("osm")
            print(f"WARN OSM mentah kosong/tidak ada; memakai {len(osm)} titik dari snapshot lama.")

    rows = bs._dedupe_cross_source([*jakarta, *tangerang, *osm])
    if not rows:
        print("Tidak ada baris yang bisa diolah.", file=sys.stderr)
        return 1

    now = datetime.now(UTC)
    per_source = Counter(row["source"] for row in rows)
    snapshot = {
        "generated_at": now.isoformat(),
        "sources": dict(per_source),
        "preserved_sources": preserved,
        "data": [bs._row_to_snapshot(row) for row in rows],
    }
    SNAPSHOT_PATH.parent.mkdir(parents=True, exist_ok=True)
    SNAPSHOT_PATH.write_text(
        json.dumps(snapshot, ensure_ascii=False, indent=1),
        encoding="utf-8",
    )

    print(f"Snapshot : {SNAPSHOT_PATH}")
    print(f"Rows     : {len(rows):,}")
    for source, count in per_source.most_common():
        print(f"  {source:20s} {count:,}")
    if preserved:
        print(f"Preserved: {', '.join(preserved)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

