"""Terapkan snapshot bank sampah ke database tanpa jaringan.

Dipakai setelah ``scripts/build_bank_snapshot.py`` bila tidak ingin menjalankan
sinkronisasi live:

    server\\.venv\\Scripts\\python.exe scripts\\apply_snapshot.py
"""

from __future__ import annotations

import asyncio
import json
import os
import sys
from datetime import UTC, datetime
from pathlib import Path

from sqlalchemy import select

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT / "server")  # database relatif harus selalu menunjuk server/
sys.path.insert(0, str(ROOT / "server"))

from app.db.session import SessionLocal, init_db
from app.models.bank import BankSampah
from app.services.bank_sync import SNAPSHOT_PATH, _apply


async def main() -> int:
    if not SNAPSHOT_PATH.exists():
        print(f"Snapshot tidak ditemukan: {SNAPSHOT_PATH}", file=sys.stderr)
        return 1
    payload = json.loads(SNAPSHOT_PATH.read_text(encoding="utf-8"))
    rows = payload.get("data") if isinstance(payload, dict) else payload
    if not isinstance(rows, list) or not rows:
        print("Snapshot tidak berisi data.", file=sys.stderr)
        return 1

    await init_db()
    now = datetime.now(UTC)
    async with SessionLocal() as db:
        existing = (await db.scalars(select(BankSampah))).all()
        by_key = {
            (bank.source, bank.external_id): bank
            for bank in existing
            if bank.external_id
        }
        seen: set[tuple[str, str]] = set()
        added = updated = 0
        for row in rows:
            if not isinstance(row, dict) or not row.get("name") or not row.get("external_id"):
                continue
            key = (str(row["source"]), str(row["external_id"]))
            seen.add(key)
            bank = by_key.get(key)
            if bank is None:
                bank = BankSampah(
                    name=row["name"],
                    source=key[0],
                    external_id=key[1],
                    is_verified=bool(row.get("is_verified")),
                )
                db.add(bank)
                added += 1
            else:
                updated += 1
            _apply(row, bank, now)

        snapshot_sources = {key[0] for key in seen}
        stale = [
            bank
            for bank in existing
            if bank.source in snapshot_sources
            and (bank.source, bank.external_id) not in seen
        ]
        for bank in stale:
            await db.delete(bank)

        await db.commit()
        print(f"Snapshot : {SNAPSHOT_PATH}")
        print(f"Added    : {added:,}")
        print(f"Updated  : {updated:,}")
        print(f"Removed  : {len(stale):,}")
        print(f"Total    : {len(seen):,}")
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
