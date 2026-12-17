#!/usr/bin/env python3
"""Scrape the public SIPSN dashboard into a small, filtered snapshot.

The dashboard at sampahnasional.kemenlh.go.id is server-rendered. It exposes
national KPI cards and a 500+ row table of districts/cities with waste
generation (`data-order` attribute) and the share of managed waste.

This script keeps only rows that have a province, a district/city name, a
numeric waste-generation value, and a numeric managed percentage. It then
aggregates the rows into national and provincial totals and writes the result
to `content/national_waste_data.json`, plus a copy bundled by the Flutter app.

Usage:
    python scraper/scrape_sipsn.py
"""

from __future__ import annotations

import html
import json
import re
import shutil
import sys
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
CONTENT_PATH = ROOT / "content" / "national_waste_data.json"
ASSET_PATH = ROOT / "app" / "assets" / "content" / "national_waste_data.json"

# Try the new SIPSN address first, then the legacy address.
SOURCES = [
    "https://sampahnasional.kemenlh.go.id/",
    "https://sipsn.menlhk.go.id/",
]
USER_AGENT = "EarthGoGreen/1.0 (+https://earthgogreen.app; data snapshot)"
TIMEOUT_SECONDS = 90


def fetch(url: str) -> str:
    request = Request(url, headers={"User-Agent": USER_AGENT})
    with urlopen(request, timeout=TIMEOUT_SECONDS) as response:
        charset = response.headers.get_content_charset() or "utf-8"
        return response.read().decode(charset, "replace")


def strip_tags(value: str) -> str:
    return re.sub(r"<[^>]+>", " ", value)


def clean_text(value: str) -> str:
    return re.sub(r"\s+", " ", html.unescape(strip_tags(value))).strip()


def parse_float(value: str) -> float | None:
    cleaned = value.strip()
    if not cleaned or cleaned == "-":
        return None
    cleaned = cleaned.replace(" ", "")
    # Indonesian pages use '.' for thousands and ',' for decimals.
    if "," in cleaned:
        cleaned = cleaned.replace(".", "").replace(",", ".")
    try:
        return float(cleaned)
    except ValueError:
        return None


def first_int(pattern: str, page: str) -> int | None:
    match = re.search(pattern, page, re.S)
    if not match:
        return None
    return parse_int(match.group(1))


def parse_int(value: str) -> int | None:
    cleaned = value.replace(".", "").replace(",", "").strip()
    try:
        return int(cleaned)
    except ValueError:
        return None


def page_label(page: str) -> str:
    match = re.search(r"Data Terverifikasi Update\s*(\d{4})", page)
    return f"Data Terverifikasi Update {match.group(1)}" if match else ""


def parse_national_kpis(page: str) -> dict[str, int | float | None]:
    return {
        "population": first_int(
            r"Jumlah Penduduk.*?<div class=\"kpi-value[^\"]*\">([\d.]+)", page
        ),
        "tpa_count": first_int(
            r"Jumlah TPA.*?<div class=\"kpi-value[^\"]*\">([\d.]+)", page
        ),
        "verified_regencies": first_int(
            r"Sudah Verifikasi Lapangan.*?<div class=\"yc-main\">([\d.]+)", page
        ),
        "sanction_progress_percent": (
            float(re.search(r"Progress Sanksi Administrasi.*?<div class=\"yc-main\">([\d.,]+)%", page, re.S).group(1).replace(",", "."))
            if re.search(
                r"Progress Sanksi Administrasi.*?<div class=\"yc-main\">([\d.,]+)%",
                page,
                re.S,
            )
            else None
        ),
        "regencies_total": first_int(r"([\d.]+)\s+Kota/Kabupaten", page) or 514,
    }


def parse_rows(page: str) -> tuple[list[dict], int]:
    table_start = page.find('id="detailTable"')
    if table_start == -1:
        raise ValueError("Tabel detail SIPSN tidak ditemukan di halaman.")

    table = page[table_start:]
    thead_match = re.search(r"<thead>(.*?)</thead>", table, re.S)
    tbody_match = re.search(r"<tbody>(.*?)</tbody>", table, re.S)
    if not thead_match or not tbody_match:
        raise ValueError("Struktur tabel SIPSN tidak dikenali.")

    headers = [
        clean_text(cell) for cell in re.findall(r"<th[^>]*>(.*?)</th>", thead_match.group(1), re.S)
    ]
    required = ["Provinsi", "Kota/Kabupaten", "Timbulan", "% S. Terkelola"]
    indexes = {name: headers.index(name) for name in required}

    rows = re.findall(r"<tr>(.*?)</tr>", tbody_match.group(1), re.S)
    parsed: list[dict] = []
    skipped: list[str] = []

    for row in rows:
        cells = re.findall(r"<td([^>]*)>(.*?)</td>", row, re.S)
        if len(cells) <= max(indexes.values()):
            skipped.append("row with too few cells")
            continue

        values = [clean_text(cell[1]) for cell in cells]
        province = values[indexes["Provinsi"]]
        city = values[indexes["Kota/Kabupaten"]]
        if not province or not city:
            skipped.append("empty province/city")
            continue

        raw_timbulan = cells[indexes["Timbulan"]][0]
        order_match = re.search(r'data-order="([\d.]+)"', raw_timbulan)
        waste = float(order_match.group(1)) if order_match else parse_float(
            values[indexes["Timbulan"]]
        )
        managed_percent = parse_float(values[indexes["% S. Terkelola"]])
        if waste is None or managed_percent is None:
            skipped.append("missing numeric timbulan/managed percentage")
            continue

        parsed.append(
            {
                "province": province,
                "city": city,
                "waste_tpd": waste,
                "managed_percent": managed_percent,
            }
        )

    return parsed, len(skipped)


def build_snapshot(page: str, url: str) -> dict:
    rows, skipped = parse_rows(page)
    if not rows:
        raise ValueError("Tidak ada baris SIPSN yang valid untuk diolah.")

    national = parse_national_kpis(page)
    total_waste = sum(row["waste_tpd"] for row in rows)
    total_managed = sum(
        row["waste_tpd"] * row["managed_percent"] / 100 for row in rows
    )

    provinces: dict[str, dict] = defaultdict(
        lambda: {"waste_tpd": 0.0, "managed_tpd": 0.0, "regencies": 0}
    )
    for row in rows:
        entry = provinces[row["province"]]
        entry["waste_tpd"] += row["waste_tpd"]
        entry["managed_tpd"] += row["waste_tpd"] * row["managed_percent"] / 100
        entry["regencies"] += 1

    province_rows = []
    for name, entry in sorted(
        provinces.items(), key=lambda item: item[1]["waste_tpd"], reverse=True
    ):
        waste = entry["waste_tpd"]
        province_rows.append(
            {
                "name": name,
                "waste_tpd": round(waste, 1),
                "managed_tpd": round(entry["managed_tpd"], 1),
                "managed_percent": round(
                    entry["managed_tpd"] / waste * 100 if waste else 0, 1
                ),
                "regencies": entry["regencies"],
            }
        )

    return {
        "source": {
            "name": "SIPSN — Sistem Informasi Pengelolaan Sampah Nasional",
            "publisher": (
                "Kementerian Lingkungan Hidup / Badan Pengendalian Lingkungan Hidup"
            ),
            "url": url,
            "fallback_url": "https://sipsn.menlhk.go.id/",
            "site_label": page_label(page),
        },
        "scraped_at": datetime.now(timezone.utc)
        .replace(microsecond=0)
        .isoformat()
        .replace("+00:00", "Z"),
        "national": {
            "population": national["population"],
            "tpa_count": national["tpa_count"],
            "regencies_total": national["regencies_total"],
            "regencies_with_data": len(rows),
            "waste_generated_tpd": round(total_waste, 1),
            "waste_managed_tpd": round(total_managed, 1),
            "waste_unmanaged_tpd": round(total_waste - total_managed, 1),
            "managed_percent": round(
                total_managed / total_waste * 100 if total_waste else 0, 1
            ),
            "verified_regencies": national["verified_regencies"],
            "sanction_progress_percent": national["sanction_progress_percent"],
        },
        "provinces": province_rows,
        "filter": {
            "rows_in_table": len(rows) + skipped,
            "rows_used": len(rows),
            "rows_skipped": skipped,
            "method": (
                "Hanya baris dengan provinsi, kabupaten/kota, timbulan numerik, "
                "dan % sampah terkelola yang dipakai. Angka nasional dan provinsi "
                "dihitung dari baris-baris tersebut, bukan dari kartu KPI situs."
            ),
        },
    }


def main() -> int:
    page = ""
    used_url = ""
    errors: list[str] = []

    for url in SOURCES:
        try:
            print(f" Mengambil {url} ...")
            page = fetch(url)
            used_url = url
            break
        except (HTTPError, URLError, TimeoutError, OSError) as error:
            errors.append(f"{url}: {error}")
            print(f"  Gagal: {error}", file=sys.stderr)

    if not page:
        print("Semua alamat SIPSN gagal diakses:", file=sys.stderr)
        for error in errors:
            print(f" - {error}", file=sys.stderr)
        return 1

    snapshot = build_snapshot(page, used_url)
    CONTENT_PATH.parent.mkdir(parents=True, exist_ok=True)
    ASSET_PATH.parent.mkdir(parents=True, exist_ok=True)
    payload = json.dumps(snapshot, ensure_ascii=False, indent=2) + "\n"
    CONTENT_PATH.write_text(payload, encoding="utf-8")
    shutil.copyfile(CONTENT_PATH, ASSET_PATH)

    national = snapshot["national"]
    print()
    print(f" Sumber           : {used_url}")
    print(f" Baris dipakai    : {national['regencies_with_data']}")
    print(f" Timbulan         : {national['waste_generated_tpd']:,} ton/hari")
    print(f" Terkelola        : {national['waste_managed_tpd']:,} ton/hari")
    print(f" Belum terkelola  : {national['waste_unmanaged_tpd']:,} ton/hari")
    print(f" Persen terkelola : {national['managed_percent']}%")
    print()
    print(f" Ditulis ke {CONTENT_PATH.relative_to(ROOT)}")
    print(f" Disalin ke {ASSET_PATH.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
