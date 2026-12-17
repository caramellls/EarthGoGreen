from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path
from typing import Any

DATA_PATH = Path(__file__).resolve().parents[1] / "data" / "province_waste.json"


@lru_cache(maxsize=1)
def load_province_data() -> dict[str, Any]:
    if not DATA_PATH.exists():
        return {
            "source": "SIPSN",
            "source_url": "https://sampahnasional.kemenlh.go.id/",
            "period": "-",
            "national": {},
            "provinces": [],
        }
    return json.loads(DATA_PATH.read_text(encoding="utf-8"))


def overview() -> dict[str, Any]:
    data = load_province_data()
    return {
        "source": data.get("source"),
        "source_url": data.get("source_url"),
        "export_url": data.get("export_url"),
        "period": data.get("period"),
        "generated_at": data.get("generated_at"),
        "national": data.get("national", {}),
        "provinces": [
            {key: value for key, value in row.items() if key != "cities"}
            for row in data.get("provinces", [])
        ],
    }


def find_province(name: str) -> dict[str, Any] | None:
    needle = name.strip().lower()
    for row in load_province_data().get("provinces", []):
        if str(row.get("province", "")).strip().lower() == needle:
            return row
    for row in load_province_data().get("provinces", []):
        if needle in str(row.get("province", "")).strip().lower():
            return row
    return None
