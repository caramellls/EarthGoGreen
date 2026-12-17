"""Olah ekspor SIPSN menjadi data provinsi untuk dashboard.

Input : ``data/raw/sipsn_statistik_pengelolaan_sampah.html``
Output: ``server/app/data/province_waste.json`` dan ``content/province_waste.json``

    server\\.venv\\Scripts\\python.exe scripts\\build_province_data.py
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter, defaultdict
from datetime import UTC, datetime
from html.parser import HTMLParser
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
RAW_PATH = ROOT / "data" / "raw" / "sipsn_statistik_pengelolaan_sampah.html"
SERVER_OUT = ROOT / "server" / "app" / "data" / "province_waste.json"
CONTENT_OUT = ROOT / "content" / "province_waste.json"

SOURCE = "SIPSN - Kementerian Lingkungan Hidup"
SOURCE_URL = "https://sampahnasional.kemenlh.go.id/"
EXPORT_URL = "https://sampahnasional.kemenlh.go.id/export/statistik-pengelolaan-sampah"


class TableParser(HTMLParser):
    """Ambil semua tabel HTML beserta atribut ``data-order`` tiap sel."""

    def __init__(self) -> None:
        super().__init__()
        self.tables: list[list[tuple[list[str], list[str | None]]]] = []
        self._table: list[tuple[list[str], list[str | None]]] | None = None
        self._row: list[str] | None = None
        self._orders: list[str | None] | None = None
        self._cell: list[str] | None = None
        self._cell_order: str | None = None

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attributes = dict(attrs)
        if tag == "table":
            self._table = []
        elif tag == "tr" and self._table is not None:
            self._row = []
            self._orders = []
        elif tag in {"td", "th"} and self._row is not None:
            self._cell = []
            self._cell_order = attributes.get("data-order")

    def handle_endtag(self, tag: str) -> None:
        if tag == "table" and self._table is not None:
            self.tables.append(self._table)
            self._table = None
        elif tag == "tr" and self._row is not None:
            assert self._orders is not None
            if self._table is not None:
                self._table.append((self._row, self._orders))
            self._row = None
            self._orders = None
        elif tag in {"td", "th"} and self._cell is not None:
            if self._row is not None and self._orders is not None:
                self._row.append("".join(self._cell).strip())
                self._orders.append(self._cell_order)
            self._cell = None
            self._cell_order = None

    def handle_data(self, data: str) -> None:
        if self._cell is not None:
            self._cell.append(data)


def _number(cells: list[str], orders: list[str | None], index: int) -> float:
    ordered = orders[index] if index < len(orders) else None
    if ordered:
        try:
            return float(ordered)
        except ValueError:
            pass
    raw = cells[index].replace("%", "").replace("tpd", "").strip()
    if not raw or raw == "-":
        return 0.0
    if "," in raw:
        raw = raw.replace(".", "").replace(",", ".")
    else:
        raw = raw.replace(".", "")
    try:
        return float(raw)
    except ValueError:
        return 0.0


def _integer(cells: list[str], orders: list[str | None], index: int) -> int:
    ordered = orders[index] if index < len(orders) else None
    if ordered:
        digits = "".join(ch for ch in ordered if ch.isdigit())
        if digits:
            return int(digits)
    digits = "".join(ch for ch in cells[index] if ch.isdigit())
    return int(digits) if digits else 0


def _find_detail_table(tables: list[list[tuple[list[str], list[str | None]]]]):
    for table in tables:
        if not table:
            continue
        header = table[0][0]
        if "Provinsi" in header and "Timbulan (tpd)" in header:
            return table
    return None


def _find_pairs_table(
    tables: list[list[tuple[list[str], list[str | None]]]],
    first_header: str,
) -> dict[str, str]:
    for table in tables:
        if not table:
            continue
        header = table[0][0]
        if len(header) == 2 and header[0] == first_header:
            return {
                cells[0]: cells[1]
                for cells, _orders in table[1:]
                if len(cells) >= 2 and cells[0]
            }
    return {}


def main() -> int:
    if not RAW_PATH.exists():
        print(f"Data mentah SIPSN belum ada: {RAW_PATH}", file=sys.stderr)
        print("Jalankan scripts/fetch_raw_data.py --only sipsn", file=sys.stderr)
        return 1

    html = RAW_PATH.read_text(encoding="utf-8", errors="replace")
    parser = TableParser()
    parser.feed(html)
    detail = _find_detail_table(parser.tables)
    if detail is None:
        print("Tabel detail SIPSN tidak ditemukan.", file=sys.stderr)
        return 1

    header = detail[0][0]
    index = {name: position for position, name in enumerate(header)}
    required = {"Provinsi", "Kota/Kabupaten", "Timbulan (tpd)", "BSU Aktif", "BSI Aktif"}
    missing = required - set(index)
    if missing:
        print(f"Kolom SIPSN tidak lengkap: {sorted(missing)}", file=sys.stderr)
        return 1

    provinces: dict[str, dict[str, Any]] = defaultdict(
        lambda: {
            "tpd": 0.0,
            "bsu": 0,
            "bsi": 0,
            "managed_weighted": 0.0,
            "managed_tpd": 0.0,
            "cities": [],
            "tpa": Counter(),
        }
    )

    for cells, orders in detail[1:]:
        if len(cells) < len(header):
            continue
        province = cells[index["Provinsi"]].strip()
        if not province or province == "-":
            continue
        tpd = _number(cells, orders, index["Timbulan (tpd)"])
        entry = provinces[province]
        entry["tpd"] += tpd
        entry["bsu"] += _integer(cells, orders, index["BSU Aktif"])
        entry["bsi"] += _integer(cells, orders, index["BSI Aktif"])
        managed_pct = _number(cells, orders, index["% S. Terkelola"])
        if tpd > 0:
            entry["managed_weighted"] += managed_pct * tpd
            entry["managed_tpd"] += tpd
        tpa_type = cells[index["Jenis TPA"]].strip()
        if tpa_type:
            entry["tpa"][tpa_type] += 1
        entry["cities"].append(
            {
                "city": cells[index["Kota/Kabupaten"]].strip(),
                "tpd": round(tpd, 2),
                "managed_pct": round(managed_pct, 2),
                "tpa_type": tpa_type or None,
            }
        )

    rows: list[dict[str, Any]] = []
    for province, entry in sorted(
        provinces.items(), key=lambda item: item[1]["tpd"], reverse=True
    ):
        cities = sorted(entry["cities"], key=lambda city: city["tpd"], reverse=True)
        rows.append(
            {
                "province": province,
                "tpd": round(entry["tpd"], 2),
                "annual_ton": round(entry["tpd"] * 365, 2),
                "managed_pct": (
                    round(entry["managed_weighted"] / entry["managed_tpd"], 2)
                    if entry["managed_tpd"]
                    else None
                ),
                "bsu_active": entry["bsu"],
                "bsi_active": entry["bsi"],
                "city_count": len(cities),
                "tpa_types": dict(entry["tpa"]),
                "cities": cities,
            }
        )

    national_tpd = sum(row["tpd"] for row in rows)
    national_managed = sum(
        (row["managed_pct"] or 0.0) * row["tpd"] for row in rows
    )
    summary = _find_pairs_table(parser.tables, "Indikator")
    facilities = _find_pairs_table(parser.tables, "Kategori")
    exported_match = re.search(r"Diekspor:\s*([0-9/]+\s+[0-9:]+)", html)
    exported_at = exported_match.group(1) if exported_match else None

    payload = {
        "source": SOURCE,
        "source_url": SOURCE_URL,
        "export_url": EXPORT_URL,
        "period": "Data terverifikasi 2026",
        "generated_at": datetime.now(UTC).date().isoformat(),
        "exported_at": exported_at,
        "summary": summary,
        "facilities": facilities,
        "national": {
            "tpd": round(national_tpd, 2),
            "annual_ton": round(national_tpd * 365, 2),
            "managed_pct": (
                round(national_managed / national_tpd, 2) if national_tpd else None
            ),
            "bsu_active": sum(row["bsu_active"] for row in rows),
            "bsi_active": sum(row["bsi_active"] for row in rows),
            "city_count": sum(row["city_count"] for row in rows),
            "province_count": len(rows),
        },
        "provinces": rows,
    }

    for path in (SERVER_OUT, CONTENT_OUT):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(
            json.dumps(payload, ensure_ascii=False, indent=1),
            encoding="utf-8",
        )

    official_tpd = summary.get("Timbulan (tpd)")
    print(f"Provinsi : {len(rows)}")
    print(f"Total    : {national_tpd:,.2f} tpd")
    print(f"Tahunan  : {national_tpd * 365:,.0f} ton")
    print(f"Terkelola: {payload['national']['managed_pct']}%")
    print(f"BSU/BSI  : {payload['national']['bsu_active']:,} / {payload['national']['bsi_active']:,}")
    if official_tpd:
        print(f"Ringkasan SIPSN: {official_tpd} tpd (selisih pembulatan baris detail)")
    for row in rows[:5]:
        print(f"  {row['province']:20s} {row['tpd']:>12,.2f} tpd")
    print(f"Output   : {SERVER_OUT}")
    print(f"           {CONTENT_OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
