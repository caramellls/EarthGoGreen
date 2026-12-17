from __future__ import annotations

import re
from typing import Any

import httpx

OPEN_FOOD_FACTS = "https://world.openfoodfacts.org/api/v2/product/{code}.json"
USER_AGENT = "EarthGoGreen/1.3 (barcode packaging lookup; +https://earthgogreen.app)"

CATEGORY_RULES: list[tuple[str, tuple[str, ...]]] = [
    ("b3", ("battery", "baterai", "electronic", "elektronik", "paint", "cat", "medicine", "obat", "aerosol", "chemical", "kimia", "lampu", "bulb")),
    ("residu", ("styrofoam", "styrene", "cigarette", "rokok", "diaper", "popok", "sanitary", "pembalut", "masker", "mask", "coffee capsule", "kapsul kopi")),
    ("organik", ("organic", "organik", "food", "makanan", "fruit", "buah", "vegetable", "sayur", "compost", "kompos", "tea", "teh", "coffee", "kopi")),
    ("anorganik_daur_ulang", ("plastic", "plastik", "pet", "hdpe", "pp", "glass", "kaca", "aluminium", "aluminum", "metal", "logam", "can", "kaleng", "tin", "paper", "kertas", "cardboard", "kardus", "carton", "karton")),
]

CATEGORY_COPY: dict[str, dict[str, Any]] = {
    "anorganik_daur_ulang": {
        "item": {"id": "Kemasan daur ulang", "en": "Recyclable packaging"},
        "reason": {
            "id": "Bahan kemasan biasanya plastik, kertas, kaca, atau logam yang bisa didaur ulang.",
            "en": "The packaging is usually plastic, paper, glass, or metal and can be recycled.",
        },
        "note": {
            "id": "Kosongkan, bilas, dan keringkan kemasan sebelum disetor ke bank sampah.",
            "en": "Empty, rinse, and dry the packaging before dropping it at a waste bank.",
        },
    },
    "anorganik_guna_ulang": {
        "item": {"id": "Kemasan guna ulang", "en": "Reusable packaging"},
        "reason": {
            "id": "Wadah yang masih utuh lebih baik dipakai ulang sebelum didaur ulang.",
            "en": "An intact container is better reused before it is recycled.",
        },
        "note": {
            "id": "Cek kondisi tutup dan badan wadah; pakai ulang untuk keperluan yang sama.",
            "en": "Check the lid and body; reuse it for the same purpose when possible.",
        },
    },
    "organik": {
        "item": {"id": "Sisa makanan organik", "en": "Organic food waste"},
        "reason": {
            "id": "Produk makanan dan sisa organik dapat dikompos atau diolah menjadi pupuk.",
            "en": "Food products and organic leftovers can be composted or turned into fertiliser.",
        },
        "note": {
            "id": "Pisahkan dari kemasan plastik, lalu kompos di rumah atau setor ke pengelola organik.",
            "en": "Separate it from plastic packaging, then compost at home or drop it at an organic processor.",
        },
    },
    "b3": {
        "item": {"id": "Limbah B3 rumah tangga", "en": "Household hazardous waste"},
        "reason": {
            "id": "Produk ini berpotensi mengandung bahan berbahaya bagi lingkungan.",
            "en": "This product may contain materials that are hazardous to the environment.",
        },
        "note": {
            "id": "Jangan dibuang ke tong biasa. Simpan aman dan serahkan ke drop point B3.",
            "en": "Do not put it in a regular bin. Store it safely and take it to a B3 drop point.",
        },
    },
    "residu": {
        "item": {"id": "Residu rumah tangga", "en": "Household residual waste"},
        "reason": {
            "id": "Bahan ini sulit didaur ulang dan tidak mudah terurai.",
            "en": "This material is hard to recycle and does not break down easily.",
        },
        "note": {
            "id": "Kurangi pemakaiannya. Buang ke residu hanya jika tidak ada jalur daur ulang.",
            "en": "Reduce its use. Put it in residual waste only when no recycling route exists.",
        },
    },
}


def _digits(value: str) -> str:
    return re.sub(r"\D", "", value or "")


def suggest_category(product: dict[str, Any]) -> tuple[str, str]:
    haystack = " ".join(
        str(product.get(key) or "")
        for key in ("categories", "packaging", "product_name", "brands", "generic_name")
    ).lower()
    for category, keywords in CATEGORY_RULES:
        if any(keyword in haystack for keyword in keywords):
            return category, "keyword"
    if product.get("packaging") or product.get("categories"):
        return "anorganik_daur_ulang", "packaging"
    return "residu", "unknown"


def _suggestion(category: str) -> dict[str, Any]:
    copy = CATEGORY_COPY.get(category, CATEGORY_COPY["residu"])
    return {"category": category, **copy}


async def lookup(code: str) -> dict[str, Any]:
    barcode = _digits(code)
    if not 8 <= len(barcode) <= 14:
        return {
            "barcode": barcode,
            "found": False,
            "source": "local",
            "error": "INVALID_CODE",
            "suggestion": _suggestion("residu"),
        }
    try:
        async with httpx.AsyncClient(
            headers={"User-Agent": USER_AGENT},
            trust_env=False,
            timeout=15,
        ) as client:
            response = await client.get(
                OPEN_FOOD_FACTS.format(code=barcode),
                params={
                    "fields": (
                        "code,product_name,product_name_id,brands,quantity,categories,"
                        "packaging,image_front_small_url,generic_name"
                    )
                },
            )
        if response.status_code == 404:
            return {
                "barcode": barcode,
                "found": False,
                "source": "openfoodfacts",
                "suggestion": _suggestion("residu"),
            }
        if response.status_code >= 500:
            raise httpx.HTTPStatusError(
                f"HTTP {response.status_code}", request=response.request, response=response
            )
        payload = response.json()
    except (httpx.HTTPError, ValueError, OSError):
        return {
            "barcode": barcode,
            "found": False,
            "source": "openfoodfacts",
            "error": "NETWORK",
            "suggestion": _suggestion("residu"),
        }

    product = payload.get("product") if isinstance(payload, dict) else None
    if payload.get("status") != 1 or not isinstance(product, dict):
        return {
            "barcode": barcode,
            "found": False,
            "source": "openfoodfacts",
            "suggestion": _suggestion("residu"),
        }

    category, reason_key = suggest_category(product)
    name = product.get("product_name") or product.get("product_name_id")
    return {
        "barcode": barcode,
        "found": True,
        "source": "openfoodfacts",
        "product_name": name or None,
        "brand": product.get("brands") or None,
        "quantity": product.get("quantity") or None,
        "categories": product.get("categories") or None,
        "packaging": product.get("packaging") or None,
        "image_url": product.get("image_front_small_url") or None,
        "matched_by": reason_key,
        "suggestion": _suggestion(category),
    }

