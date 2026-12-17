"""Refresh the waste-bank table and bundled snapshot.

Usage (from the repository root):

    server\\.venv\\Scripts\\python.exe scripts\\sync_banks.py
"""

from __future__ import annotations

import asyncio
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT / "server")  # database relatif harus selalu menunjuk server/
sys.path.insert(0, str(ROOT / "server"))

from app.db.session import SessionLocal, init_db
from app.services.bank_sync import sync_banks


async def main() -> None:
    await init_db()
    async with SessionLocal() as db:
        stats = await sync_banks(db)
    print(f"found={stats.found} upserted={stats.upserted} removed={stats.removed}")
    print(f"per_source={stats.per_source}")
    if stats.errors:
        print("errors:")
        for error in stats.errors:
            print(f"  - {error}")


if __name__ == "__main__":
    asyncio.run(main())
