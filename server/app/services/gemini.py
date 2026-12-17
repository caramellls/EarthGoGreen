from __future__ import annotations

import asyncio
import base64
import hashlib
import json
import re
from typing import Any

import httpx

from app.core.config import settings

CATEGORIES = ("organik", "anorganik_guna_ulang", "anorganik_daur_ulang", "b3", "residu")

BILINGUAL: dict[str, Any] = {
    "type": "object",
    "properties": {"id": {"type": "string"}, "en": {"type": "string"}},
    "required": ["id", "en"],
}

STEP_SCHEMA: dict[str, Any] = {
    "type": "object",
    "properties": {
        "title": BILINGUAL,
        "description": BILINGUAL,
    },
    "required": ["title", "description"],
}

RECYCLABILITY = ("recyclable", "reusable", "compostable", "hazardous", "residual")

BOUNDING_BOX_SCHEMA: dict[str, Any] = {
    "type": "object",
    "properties": {
        "x": {"type": "number"},
        "y": {"type": "number"},
        "width": {"type": "number"},
        "height": {"type": "number"},
    },
    "required": ["x", "y", "width", "height"],
}

OBJECT_SCHEMA: dict[str, Any] = {
    "type": "object",
    "properties": {
        "item": BILINGUAL,
        "category": {"type": "string", "enum": list(CATEGORIES)},
        "confidence": {"type": "number"},
        "material": BILINGUAL,
        "recyclability": {"type": "string", "enum": list(RECYCLABILITY)},
        "recyclability_note": BILINGUAL,
        "detected_text": {"type": "string"},
        "text_confidence": {"type": "number"},
        "bounding_box": BOUNDING_BOX_SCHEMA,
    },
    "required": [
        "item",
        "category",
        "confidence",
        "material",
        "recyclability",
        "recyclability_note",
        "detected_text",
        "text_confidence",
    ],
}

RESPONSE_SCHEMA: dict[str, Any] = {
    "type": "object",
    "properties": {
        "item": BILINGUAL,
        "category": {"type": "string", "enum": list(CATEGORIES)},
        "confidence": {"type": "number"},
        "material": BILINGUAL,
        "detected_text": {"type": "string"},
        "reason": BILINGUAL,
        "objects": {
            "type": "array",
            "items": OBJECT_SCHEMA,
        },
        "ideas": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "title": BILINGUAL,
                    "description": BILINGUAL,
                    "difficulty": {"type": "string", "enum": ["mudah", "sedang", "sulit"]},
                    "tools": {"type": "array", "items": BILINGUAL},
                    "materials": {"type": "array", "items": BILINGUAL},
                    "steps": {"type": "array", "items": STEP_SCHEMA},
                    "safety": BILINGUAL,
                },
                "required": [
                    "title",
                    "description",
                    "difficulty",
                    "tools",
                    "materials",
                    "steps",
                    "safety",
                ],
            },
        },
    },
    "required": [
        "item",
        "category",
        "confidence",
        "material",
        "detected_text",
        "reason",
        "objects",
        "ideas",
    ],
}

PROMPT = """Kamu adalah asisten deteksi multi-objek, klasifikasi, OCR, dan daur ulang sampah
untuk EarthGoGreen. Analisis gambar resolusi penuh dengan sangat teliti.

TUGAS 1 — DETEKSI MULTI-OBJEK
- Temukan SEMUA objek sampah/benda yang terlihat dalam satu foto (1 sampai 8 objek).
  Contoh: botol plastik, kaleng, kardus, sisa makanan, baterai, gelas kaca, kantong plastik.
- Jangan menggabungkan beberapa benda berbeda menjadi satu objek. Jangan membuat objek
  untuk latar belakang, lantai, meja, tangan, atau bayangan.
- Untuk setiap objek isi "item" (nama benda spesifik), "category", "confidence",
  "material" (bahan dominan: PET, HDPE, kaca, kertas, aluminium, organik, baterai lithium, dll).

TUGAS 2 — KLASIFIKASI PER OBJEK
Kategori yang diizinkan:
- organik: sisa makhluk hidup yang mudah terurai
- anorganik_guna_ulang: material anorganik yang masih layak dipakai ulang
- anorganik_daur_ulang: material anorganik yang bisa didaur ulang menjadi bahan baru
- b3: limbah bahan berbahaya dan beracun
- residu: sampah yang tidak dapat didaur ulang

TUGAS 3 — DAYA DAUR ULANG PER OBJEK (recyclability)
Pilih tepat satu nilai per objek dan jelaskan alasannya di "recyclability_note":
- reusable: masih bisa dipakai ulang apa adanya (botol kaca utuh, wadah food-grade bersih)
- recyclable: bisa didaur ulang menjadi bahan baru (PET, kaleng aluminium, kardus bersih)
- compostable: bisa dikompos (sisa sayur/buah, daun kering)
- hazardous: limbah B3 yang butuh penanganan khusus (baterai, lampu, elektronik, bahan kimia)
- residual: tidak dapat didaur ulang/dikompos (styrofoam kotor, puntung rokok, plastik multilayer)
Nilai harus konsisten dengan kategori dan material objek tersebut.

TUGAS 4 — OCR MULTI-OBJEK DENGAN PRESISI TINGGI
- Baca teks pada SETIAP objek secara terpisah dan isi "detected_text" objek tersebut.
  Jangan menyalin teks milik objek lain ke objek yang salah.
- Fokus pada teks kecil: merek, nama produk, komposisi/ingredients, kode daur ulang
  (mis. PET 1, HDPE 2), berat/volume, tanggal kedaluwarsa, nomor batch, instruksi,
  peringatan, simbol, dan tulisan pada label kemasan.
- Periksa seluruh area objek, termasuk label melengkung, tepi, dan tulisan berukuran kecil.
  Pertahankan huruf besar/kecil, angka, tanda baca, dan simbol seperti apa adanya.
- JANGAN menebak, melengkapi kata yang terpotong, atau mengarang teks. Jika teks buram,
  terpotong, atau tidak yakin, kosongkan atau tulis hanya bagian yang benar-benar terbaca.
- "text_confidence" berisi 0..1 sesuai keyakinan pembacaan (0 jika tidak ada teks).
- Gabungkan semua teks objek yang unik ke "detected_text" tingkat atas, dipisah " | ".

TUGAS 5 — BOUNDING BOX (OPSIONAL, khusus object detection)
- "bounding_box" berisi koordinat kotak deteksi objek dalam gambar:
  x dan y = pojok kiri atas, width dan height = lebar/tinggi kotak,
  semuanya angka relatif 0..1 (contoh: x=0.12, y=0.30, width=0.25, height=0.45).
- Kotak harus mengelilingi objek secara pas, tidak tumpang tindih berlebihan.
- bounding_box OPSIONAL: sertakan hanya bila kamu yakin dengan posisi objek. Jika tidak
  yakin atau objek tidak terlihat jelas, JANGAN sertakan field bounding_box.

ATURAN UMUM
1. Jawab dalam DUA bahasa: Indonesia (id) dan Inggris (en). Semua field teks berupa
   objek {"id": "...", "en": "..."}.
2. Field tingkat atas ("item", "category", "confidence", "material", "reason") mengikuti
   objek utama (objek dengan confidence tertinggi). "detected_text" tingkat atas adalah
   gabungan unik OCR semua objek.
3. "reason" menjelaskan bukti visual yang mendukung kategori objek utama.
4. Berikan 3-5 ide pemanfaatan/daur ulang yang praktis, aman, dan berbeda untuk objek utama.
5. Setiap ide wajib punya 2-5 alat, 2-5 bahan, 3-6 langkah berurutan, dan satu catatan keselamatan.
6. Jangan menyarankan membakar plastik, mencampur bahan kimia, atau membongkar baterai.
   Untuk limbah B3, prioritaskan penyimpanan aman dan penyerahan ke drop point resmi.
7. Jika gambar bukan sampah atau tidak jelas, buat satu objek dengan kategori "residu",
   confidence rendah, dan jelaskan alasannya pada "reason". Bila tidak ada objek yang bisa
   didaur ulang, tetap berikan 3 ide pencegahan/edukasi yang aman dan relevan (mis. unggah
   foto lebih jelas, pisahkan sampah, kurangi kemasan sekali pakai).

Kembalikan hanya JSON sesuai skema."""


class AIServiceError(Exception):
    pass


def _clean_json(text: str) -> str:
    text = text.strip()
    text = re.sub(r"^```(?:json)?\s*", "", text)
    text = re.sub(r"\s*```$", "", text)
    return text.strip()


def _clamp(value: Any, default: float = 0.0) -> float:
    try:
        number = float(value)
    except (TypeError, ValueError):
        return default
    if number != number:  # NaN
        return default
    return max(0.0, min(1.0, number))


def _bounding_box(value: Any) -> dict[str, float] | None:
    """Validasi koordinat relatif 0..1; terima juga skala 0..1000 dari model."""
    if not isinstance(value, dict):
        return None
    try:
        raw = [float(value.get(key)) for key in ("x", "y", "width", "height")]
    except (TypeError, ValueError):
        return None
    if any(number != number or number < 0 for number in raw):
        return None
    if max(raw) > 1.0:
        if max(raw) <= 1000.0:
            raw = [number / 1000.0 for number in raw]
        else:
            return None
    x, y, width, height = (max(0.0, min(1.0, number)) for number in raw)
    width = min(width, 1.0 - x)
    height = min(height, 1.0 - y)
    if width < 0.01 or height < 0.01:
        return None
    return {
        "x": round(x, 4),
        "y": round(y, 4),
        "width": round(width, 4),
        "height": round(height, 4),
    }


def _bilingual(value: Any, fallback: str = "-") -> dict[str, str]:
    if isinstance(value, dict):
        id_text = str(value.get("id") or value.get("en") or fallback).strip()
        en_text = str(value.get("en") or value.get("id") or fallback).strip()
        return {"id": id_text or fallback, "en": en_text or fallback}
    text = str(value or fallback).strip()
    return {"id": text or fallback, "en": text or fallback}


def _bilingual_list(value: Any) -> list[dict[str, str]]:
    if not isinstance(value, list):
        return []
    return [_bilingual(item) for item in value if str(item).strip()]


def _steps(value: Any) -> list[dict[str, Any]]:
    if not isinstance(value, list):
        return []
    steps: list[dict[str, Any]] = []
    for item in value:
        if not isinstance(item, dict):
            continue
        title = _bilingual(item.get("title"), "Langkah")
        description = _bilingual(item.get("description"), "")
        if description["id"] or description["en"]:
            steps.append({"title": title, "description": description})
    return steps


_RECYCLABILITY_BY_CATEGORY = {
    "organik": "compostable",
    "anorganik_guna_ulang": "reusable",
    "anorganik_daur_ulang": "recyclable",
    "b3": "hazardous",
    "residu": "residual",
}


def _recyclability(category: str, value: Any) -> str:
    candidate = str(value or "").strip().lower()
    if candidate in RECYCLABILITY:
        return candidate
    return _RECYCLABILITY_BY_CATEGORY.get(category, "residual")


def _normalize_object(value: Any, fallback_category: str) -> dict[str, Any] | None:
    if not isinstance(value, dict):
        return None
    item = _bilingual(value.get("item"), "")
    if not item["id"].strip() or not item["en"].strip():
        return None
    category = value.get("category")
    if category not in CATEGORIES:
        category = fallback_category
    text = str(value.get("detected_text") or "").strip()[:300]
    recyclability = _recyclability(category, value.get("recyclability"))
    payload: dict[str, Any] = {
        "item": item,
        "category": category,
        "confidence": round(_clamp(value.get("confidence")), 3),
        "material": _bilingual(value.get("material"), "-"),
        "recyclability": recyclability,
        "recyclability_note": _bilingual(value.get("recyclability_note"), "-"),
        "detected_text": text,
        "text_confidence": round(_clamp(value.get("text_confidence")), 3),
    }
    box = _bounding_box(value.get("bounding_box"))
    if box is not None:
        payload["bounding_box"] = box
    return payload


def _validate(result: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(result, dict):
        raise AIServiceError("Respons AI bukan objek JSON.")
    category = result.get("category")
    if category not in CATEGORIES:
        raise AIServiceError(f"Kategori AI tidak dikenal: {category}")
    ideas = result.get("ideas")
    if not isinstance(ideas, list):
        raise AIServiceError("Format ide AI tidak valid.")
    # Model dapat mengembalikan 1 ide "tidak ada objek" untuk foto non-sampah.
    # Terima 0..5 ide; prompt tetap meminta 3-5 untuk gambar sampah normal.
    ideas = ideas[:5]
    for key in ("item", "reason", "material"):
        value = result.get(key)
        if not isinstance(value, dict) or not value.get("id") or not value.get("en"):
            raise AIServiceError(f"Field {key} harus bilingual.")
    try:
        confidence = float(result.get("confidence", 0))
    except (TypeError, ValueError) as exc:
        raise AIServiceError("Confidence AI tidak valid.") from exc

    normalized_ideas = []
    for idea in ideas:
        if not isinstance(idea, dict):
            raise AIServiceError("Format ide AI tidak valid.")
        title = _bilingual(idea.get("title"))
        description = _bilingual(idea.get("description"))
        difficulty = str(idea.get("difficulty") or "mudah").lower()
        if difficulty not in ("mudah", "sedang", "sulit"):
            difficulty = "mudah"
        normalized_ideas.append(
            {
                "title": title,
                "description": description,
                "difficulty": difficulty,
                "tools": _bilingual_list(idea.get("tools")),
                "materials": _bilingual_list(idea.get("materials")),
                "steps": _steps(idea.get("steps")),
                "safety": _bilingual(idea.get("safety"), ""),
            }
        )

    result["confidence"] = max(0.0, min(1.0, confidence))
    result["item"] = _bilingual(result["item"])
    result["reason"] = _bilingual(result["reason"])
    result["material"] = _bilingual(result["material"])

    raw_objects = result.get("objects")
    objects: list[dict[str, Any]] = []
    if isinstance(raw_objects, list):
        for entry in raw_objects[:8]:
            normalized = _normalize_object(entry, result["category"])
            if normalized is not None:
                objects.append(normalized)
    if not objects:
        existing_text = str(result.get("detected_text") or "").strip()[:300]
        objects.append(
            {
                "item": result["item"],
                "category": result["category"],
                "confidence": result["confidence"],
                "material": result["material"],
                "recyclability": _recyclability(result["category"], None),
                "recyclability_note": _bilingual(None, "-"),
                "detected_text": existing_text,
                "text_confidence": 0.0,
            }
        )
    result["objects"] = objects

    # Gabungkan OCR unik per objek agar teks dari objek kecil tidak hilang.
    texts: list[str] = []
    for obj in objects:
        text = str(obj.get("detected_text") or "").strip()
        if text and text not in texts:
            texts.append(text)
    combined = " | ".join(texts)
    existing_text = str(result.get("detected_text") or "").strip()
    if not combined and existing_text:
        combined = existing_text
    result["detected_text"] = combined[:600]
    result["ideas"] = normalized_ideas
    return result


async def classify_waste(
    image_bytes: bytes, mime_type: str = "image/jpeg"
) -> tuple[dict[str, Any], str]:
    """Return (classification, source). Falls back to a deterministic mock in dev."""
    if not settings.gemini_api_key:
        return _mock_result(image_bytes), "mock"

    payload = {
        "contents": [
            {
                "role": "user",
                "parts": [
                    {"text": PROMPT},
                    {
                        "inline_data": {
                            "mime_type": mime_type or "image/jpeg",
                            "data": base64.b64encode(image_bytes).decode("ascii"),
                        }
                    },
                ],
            }
        ],
        "generationConfig": {
            "responseMimeType": "application/json",
            "responseSchema": RESPONSE_SCHEMA,
            "temperature": 0.1,
        },
    }
    model_candidates = [
        model.strip()
        for model in settings.gemini_model.split(",")
        if model.strip()
    ]
    model_candidates += [
        model.strip()
        for model in settings.gemini_fallback_models.split(",")
        if model.strip() and model.strip() not in model_candidates
    ]
    last_error: Exception | None = None
    for model in model_candidates:
        url = (
            "https://generativelanguage.googleapis.com/v1beta/models/"
            f"{model}:generateContent"
        )
        for attempt in range(2):
            try:
                async with httpx.AsyncClient(timeout=45.0, trust_env=False) as client:
                    response = await client.post(
                        url,
                        headers={"x-goog-api-key": settings.gemini_api_key},
                        json=payload,
                    )
                if response.status_code in (429, 500, 502, 503, 504):
                    last_error = AIServiceError(
                        f"Gemini HTTP {response.status_code} ({model})"
                    )
                    await asyncio.sleep(1.0 * (attempt + 1))
                    continue
                if response.status_code >= 400:
                    detail = response.text[:300].replace(settings.gemini_api_key, "***")
                    last_error = AIServiceError(
                        f"Gemini HTTP {response.status_code} ({model}): {detail}"
                    )
                    break
                body = response.json()
                candidates = body.get("candidates") or []
                if not candidates:
                    blocked = (body.get("promptFeedback") or {}).get("blockReason", "kosong")
                    last_error = AIServiceError(
                        f"Gemini tidak mengembalikan hasil ({blocked})."
                    )
                    break
                parts = candidates[0].get("content", {}).get("parts", [])
                text = "".join(
                    part.get("text", "")
                    for part in parts
                    if isinstance(part, dict) and not part.get("thought")
                )
                result = json.loads(_clean_json(text))
                return _validate(result), "gemini"
            except (
                httpx.HTTPError,
                KeyError,
                IndexError,
                json.JSONDecodeError,
                AIServiceError,
            ) as exc:
                last_error = exc
                await asyncio.sleep(0.5 * (attempt + 1))
    raise AIServiceError(f"Gagal memanggil Gemini: {last_error}")


def _l(id_text: str, en_text: str) -> dict[str, str]:
    return {"id": id_text, "en": en_text}


_MOCK_MATERIAL = {
    "organik": _l("Sisa makanan", "Food scraps"),
    "anorganik_guna_ulang": _l("Kaca", "Glass"),
    "anorganik_daur_ulang": _l("Plastik PET", "PET plastic"),
    "b3": _l("Logam dan elektrolit baterai", "Battery metals and electrolyte"),
    "residu": _l("Campuran", "Mixed material"),
}

_MOCK_TEXT = {
    "organik": "",
    "anorganik_guna_ulang": "BOTOL KACA",
    "anorganik_daur_ulang": "PET 1",
    "b3": "Li-ion 3.7V",
    "residu": "",
}

_MOCK_DETAILS: dict[str, list[dict[str, Any]]] = {
    "organik": [
        {
            "tools": [_l("Ember berlubang", "Holed bucket"), _l("Sekop kecil", "Small shovel")],
            "materials": [
                _l("Sisa sayur dan buah", "Vegetable and fruit scraps"),
                _l("Daun kering", "Dry leaves"),
                _l("Tanah", "Soil"),
            ],
            "steps": [
                {
                    "title": _l("Buat lapisan dasar", "Create the base layer"),
                    "description": _l(
                        "Isi dasar ember dengan tanah setebal 5 cm.",
                        "Fill the bottom of the bucket with 5 cm of soil.",
                    ),
                },
                {
                    "title": _l("Susun bahan", "Layer the material"),
                    "description": _l(
                        "Tambahkan sisa organik, lalu tutup dengan daun kering.",
                        "Add organic scraps, then cover with dry leaves.",
                    ),
                },
                {
                    "title": _l("Aduk dan panen", "Turn and harvest"),
                    "description": _l(
                        "Aduk seminggu sekali; panen setelah 4–8 minggu.",
                        "Turn weekly; harvest after 4–8 weeks.",
                    ),
                },
            ],
            "safety": _l(
                "Jangan masukkan daging, minyak, atau plastik.",
                "Do not add meat, oil, or plastic.",
            ),
        },
        {
            "tools": [_l("Ayakan", "Sieve"), _l("Sarung tangan", "Gloves")],
            "materials": [
                _l("Kompos matang", "Mature compost"),
                _l("Tanah pot", "Potting soil"),
                _l("Air", "Water"),
            ],
            "steps": [
                {
                    "title": _l("Ayak kompos", "Sieve the compost"),
                    "description": _l(
                        "Ayak kompos matang agar teksturnya halus.",
                        "Sieve mature compost for a finer texture.",
                    ),
                },
                {
                    "title": _l("Campur media", "Mix the medium"),
                    "description": _l(
                        "Campur 1 bagian kompos dengan 3 bagian tanah.",
                        "Mix 1 part compost with 3 parts soil.",
                    ),
                },
                {
                    "title": _l("Siram tanaman", "Water the plants"),
                    "description": _l(
                        "Gunakan campuran untuk pot, lalu siram secukupnya.",
                        "Use the mix in pots, then water lightly.",
                    ),
                },
            ],
            "safety": _l(
                "Cuci tangan setelah memegang kompos.",
                "Wash your hands after handling compost.",
            ),
        },
        {
            "tools": [_l("Timbangan dapur", "Kitchen scale"), _l("Toples", "Jar")],
            "materials": [
                _l("Kulit buah", "Fruit peels"),
                _l("Gula", "Sugar"),
                _l("Air", "Water"),
            ],
            "steps": [
                {
                    "title": _l("Timbang bahan", "Weigh the ingredients"),
                    "description": _l(
                        "Gunakan 3 bagian kulit buah, 1 gula, dan 10 air.",
                        "Use 3 parts peels, 1 part sugar, and 10 parts water.",
                    ),
                },
                {
                    "title": _l("Fermentasi", "Ferment"),
                    "description": _l(
                        "Tutup longgar dan buka gas setiap 2–3 hari.",
                        "Close loosely and release gas every 2–3 days.",
                    ),
                },
                {
                    "title": _l("Saring", "Strain"),
                    "description": _l(
                        "Setelah 3 bulan, saring dan encerkan sebelum dipakai.",
                        "After 3 months, strain and dilute before use.",
                    ),
                },
            ],
            "safety": _l(
                "Jangan diminum dan jauhkan dari anak-anak.",
                "Do not drink and keep away from children.",
            ),
        },
    ],
    "anorganik_guna_ulang": [
        {
            "tools": [_l("Sikat botol", "Bottle brush"), _l("Gunting", "Scissors")],
            "materials": [_l("Botol kaca", "Glass bottle"), _l("Air", "Water"), _l("Bunga", "Flowers")],
            "steps": [
                {
                    "title": _l("Bersihkan botol", "Clean the bottle"),
                    "description": _l(
                        "Rendam label, sikat bagian dalam, lalu keringkan.",
                        "Soak off the label, brush inside, then dry.",
                    ),
                },
                {
                    "title": _l("Isi air", "Add water"),
                    "description": _l(
                        "Isi sepertiga botol dengan air bersih.",
                        "Fill one-third of the bottle with clean water.",
                    ),
                },
                {
                    "title": _l("Atur bunga", "Arrange the flowers"),
                    "description": _l(
                        "Potong tangkai miring dan atur sesuai tinggi vas.",
                        "Cut stems at an angle and arrange to the vase height.",
                    ),
                },
            ],
            "safety": _l(
                "Jauhkan dari tepi meja agar tidak pecah.",
                "Keep away from table edges so it does not break.",
            ),
        },
        {
            "tools": [_l("Lampu LED baterai", "Battery LED string"), _l("Lem tembak", "Hot glue")],
            "materials": [_l("Botol kaca", "Glass bottle"), _l("Baterai", "Batteries")],
            "steps": [
                {
                    "title": _l("Keringkan botol", "Dry the bottle"),
                    "description": _l(
                        "Pastikan bagian dalam benar-benar kering.",
                        "Make sure the inside is completely dry.",
                    ),
                },
                {
                    "title": _l("Masukkan lampu", "Insert the light"),
                    "description": _l(
                        "Masukkan rangkaian LED dan sembunyikan baterai di alas.",
                        "Insert the LED string and hide the battery at the base.",
                    ),
                },
                {
                    "title": _l("Nyalakan", "Switch it on"),
                    "description": _l(
                        "Letakkan di tempat datar dan nyalakan lampu.",
                        "Place it on a flat surface and switch it on.",
                    ),
                },
            ],
            "safety": _l(
                "Gunakan LED, jangan lilin terbuka.",
                "Use LEDs, never an open flame.",
            ),
        },
        {
            "tools": [_l("Corong", "Funnel"), _l("Label", "Label")],
            "materials": [
                _l("Botol kaca bersih", "Clean glass bottle"),
                _l("Bumbu kering", "Dry spices"),
            ],
            "steps": [
                {
                    "title": _l("Keringkan", "Dry it"),
                    "description": _l(
                        "Botol harus kering agar bumbu tidak menggumpal.",
                        "The bottle must be dry so spices do not clump.",
                    ),
                },
                {
                    "title": _l("Isi bumbu", "Fill with spices"),
                    "description": _l(
                        "Gunakan corong agar bumbu tidak tumpah.",
                        "Use a funnel so the spices do not spill.",
                    ),
                },
                {
                    "title": _l("Beri label", "Label it"),
                    "description": _l(
                        "Tulis nama dan tanggal isi pada label.",
                        "Write the name and fill date on the label.",
                    ),
                },
            ],
            "safety": _l(
                "Pastikan botol tidak retak sebelum dipakai.",
                "Make sure the bottle is not cracked before use.",
            ),
        },
    ],
    "anorganik_daur_ulang": [
        {
            "tools": [_l("Gunting", "Scissors"), _l("Paku", "Nail"), _l("Tali", "String")],
            "materials": [
                _l("Botol plastik 1,5 L", "1.5 L plastic bottle"),
                _l("Tanah", "Soil"),
                _l("Bibit", "Seedling"),
            ],
            "steps": [
                {
                    "title": _l("Potong botol", "Cut the bottle"),
                    "description": _l(
                        "Potong bagian atas dan haluskan tepinya.",
                        "Cut the top and smooth the edge.",
                    ),
                },
                {
                    "title": _l("Buat drainase", "Add drainage"),
                    "description": _l(
                        "Buat beberapa lubang kecil di bagian bawah.",
                        "Make several small holes in the bottom.",
                    ),
                },
                {
                    "title": _l("Tanam", "Plant"),
                    "description": _l(
                        "Isi tanah, tanam bibit, lalu siram secukupnya.",
                        "Add soil, plant the seedling, then water lightly.",
                    ),
                },
            ],
            "safety": _l(
                "Hati-hati saat memotong plastik.",
                "Be careful when cutting plastic.",
            ),
        },
        {
            "tools": [_l("Gunting", "Scissors"), _l("Amplas", "Sandpaper"), _l("Lem", "Glue")],
            "materials": [_l("Botol plastik", "Plastic bottle"), _l("Kain perca", "Fabric scrap")],
            "steps": [
                {
                    "title": _l("Potong botol", "Cut the bottle"),
                    "description": _l(
                        "Sisakan wadah setinggi 10–12 cm.",
                        "Keep a holder about 10–12 cm tall.",
                    ),
                },
                {
                    "title": _l("Haluskan tepi", "Smooth the edge"),
                    "description": _l(
                        "Amplas tepi potongan agar tidak tajam.",
                        "Sand the cut edge so it is not sharp.",
                    ),
                },
                {
                    "title": _l("Bungkus kain", "Wrap with fabric"),
                    "description": _l(
                        "Rekatkan kain, lalu tambahkan pita di bagian atas.",
                        "Glue the fabric, then add ribbon around the top.",
                    ),
                },
            ],
            "safety": _l(
                "Jauhkan dari sumber panas.",
                "Keep away from heat sources.",
            ),
        },
        {
            "tools": [_l("Kantong khusus", "Dedicated bag"), _l("Sarung tangan", "Gloves")],
            "materials": [_l("Botol PET bersih", "Clean PET bottles")],
            "steps": [
                {
                    "title": _l("Bilas botol", "Rinse the bottles"),
                    "description": _l(
                        "Buang sisa minuman dan lepaskan tutup.",
                        "Empty drink residue and remove the caps.",
                    ),
                },
                {
                    "title": _l("Keringkan", "Dry them"),
                    "description": _l(
                        "Keringkan botol sebelum dikemas.",
                        "Dry the bottles before bagging.",
                    ),
                },
                {
                    "title": _l("Setor", "Drop off"),
                    "description": _l(
                        "Bawa ke bank sampah atau pengepul terdekat.",
                        "Take them to the nearest waste bank or collector.",
                    ),
                },
            ],
            "safety": _l(
                "Jangan membakar plastik.",
                "Never burn plastic.",
            ),
        },
    ],
    "b3": [
        {
            "tools": [_l("Kotak plastik", "Plastic box"), _l("Selotip", "Tape"), _l("Spidol", "Marker")],
            "materials": [_l("Baterai bekas", "Used batteries"), _l("Kantong kecil", "Small bags")],
            "steps": [
                {
                    "title": _l("Siapkan kotak", "Prepare the box"),
                    "description": _l(
                        "Beri alas tisu dan label 'BATERAI BEKAS'.",
                        "Add a tissue liner and label it 'USED BATTERIES'.",
                    ),
                },
                {
                    "title": _l("Tutup terminal", "Cover the terminals"),
                    "description": _l(
                        "Tempel selotip pada kedua terminal baterai.",
                        "Tape both battery terminals.",
                    ),
                },
                {
                    "title": _l("Simpan aman", "Store safely"),
                    "description": _l(
                        "Letakkan di tempat sejuk, kering, dan jauh dari anak.",
                        "Keep it cool, dry, and away from children.",
                    ),
                },
            ],
            "safety": _l(
                "Jangan membuka atau memanaskan baterai.",
                "Do not open or heat batteries.",
            ),
        },
        {
            "tools": [_l("Sarung tangan", "Gloves"), _l("Masker", "Mask"), _l("Kotak", "Box")],
            "materials": [_l("Baterai dan lampu bekas", "Used batteries and lamps")],
            "steps": [
                {
                    "title": _l("Kelompokkan", "Group the items"),
                    "description": _l(
                        "Pisahkan baterai, lampu, dan obat kedaluwarsa.",
                        "Separate batteries, lamps, and expired medicine.",
                    ),
                },
                {
                    "title": _l("Kemas", "Pack safely"),
                    "description": _l(
                        "Bungkus lampu dengan kertas agar tidak pecah.",
                        "Wrap lamps in paper so they do not break.",
                    ),
                },
                {
                    "title": _l("Serahkan", "Hand over"),
                    "description": _l(
                        "Bawa ke drop point B3 atau bank sampah mitra.",
                        "Take them to a B3 drop point or partner waste bank.",
                    ),
                },
            ],
            "safety": _l(
                "Gunakan sarung tangan saat menangani wadah bocor.",
                "Wear gloves when handling leaking containers.",
            ),
        },
        {
            "tools": [_l("Wadah berlabel", "Labelled container"), _l("Sarung tangan", "Gloves")],
            "materials": [_l("Baterai bekas", "Used batteries")],
            "steps": [
                {
                    "title": _l("Pisahkan", "Separate"),
                    "description": _l(
                        "Jangan campur baterai dengan sampah rumah tangga.",
                        "Never mix batteries with household waste.",
                    ),
                },
                {
                    "title": _l("Beri label", "Label it"),
                    "description": _l(
                        "Tandai wadah agar semua orang di rumah tahu isinya.",
                        "Label the container so everyone at home knows.",
                    ),
                },
                {
                    "title": _l("Jadwalkan setor", "Schedule a drop-off"),
                    "description": _l(
                        "Catat tanggal setor agar tidak menumpuk.",
                        "Note the drop-off date so it does not pile up.",
                    ),
                },
            ],
            "safety": _l(
                "Jauhkan dari jangkauan anak-anak.",
                "Keep out of reach of children.",
            ),
        },
    ],
    "residu": [
        {
            "tools": [_l("Tempat sampah tertutup", "Lidded bin"), _l("Kantong", "Bag")],
            "materials": [_l("Sampah residu", "Residual waste")],
            "steps": [
                {
                    "title": _l("Pisahkan", "Separate"),
                    "description": _l(
                        "Jauhkan residu dari organik dan daur ulang.",
                        "Keep residue away from organics and recycling.",
                    ),
                },
                {
                    "title": _l("Bungkus", "Bag it"),
                    "description": _l(
                        "Gunakan kantong tertutup agar tidak berserakan.",
                        "Use a closed bag so it does not scatter.",
                    ),
                },
                {
                    "title": _l("Ikuti jadwal", "Follow the schedule"),
                    "description": _l(
                        "Letakkan sesuai jadwal pengangkutan setempat.",
                        "Put it out according to the local collection schedule.",
                    ),
                },
            ],
            "safety": _l(
                "Jangan membakar sampah residu.",
                "Do not burn residual waste.",
            ),
        },
        {
            "tools": [_l("Tas belanja", "Shopping bag"), _l("Botol minum", "Water bottle")],
            "materials": [_l("Wadah makan", "Food container")],
            "steps": [
                {
                    "title": _l("Audit sampah", "Audit your waste"),
                    "description": _l(
                        "Catat tiga barang sekali pakai yang paling sering muncul.",
                        "Note the three single-use items you see most.",
                    ),
                },
                {
                    "title": _l("Ganti", "Replace"),
                    "description": _l(
                        "Bawa tas, botol, dan wadah sendiri saat keluar.",
                        "Bring your own bag, bottle, and container.",
                    ),
                },
                {
                    "title": _l("Pertahankan", "Keep it up"),
                    "description": _l(
                        "Ulangi selama dua minggu sebelum menambah kebiasaan.",
                        "Repeat for two weeks before adding a habit.",
                    ),
                },
            ],
            "safety": _l(
                "Tidak ada risiko khusus.",
                "No special risk.",
            ),
        },
        {
            "tools": [_l("Wadah kecil", "Small container"), _l("Tisu", "Tissue")],
            "materials": [_l("Kantong kain", "Cloth bag")],
            "steps": [
                {
                    "title": _l("Bawa wadah", "Carry a container"),
                    "description": _l(
                        "Simpan wadah kecil di tas untuk sampah saat bepergian.",
                        "Keep a small container in your bag for waste on the go.",
                    ),
                },
                {
                    "title": _l("Gunakan", "Use it"),
                    "description": _l(
                        "Masukkan residu ke wadah, bukan ke lingkungan.",
                        "Put residue in the container, not the environment.",
                    ),
                },
                {
                    "title": _l("Bersihkan", "Clean it"),
                    "description": _l(
                        "Buang isinya ke tempat residu dan cuci wadah.",
                        "Empty it into residual waste and wash the container.",
                    ),
                },
            ],
            "safety": _l(
                "Cuci tangan setelah membuang sampah.",
                "Wash your hands after handling waste.",
            ),
        },
    ],
}


def _mock_result(image_bytes: bytes) -> dict[str, Any]:
    digest = hashlib.sha256(image_bytes).digest()
    category = CATEGORIES[digest[0] % len(CATEGORIES)]
    confidence = 0.78 + (digest[1] % 16) / 100
    samples: dict[str, dict[str, Any]] = {
        "organik": {
            "item": {"id": "Sisa Makanan", "en": "Food Waste"},
            "reason": {
                "id": "Sisa makanan termasuk sampah organik karena mudah terurai secara alami.",
                "en": "Food scraps are organic waste because they decompose naturally.",
            },
            "ideas": [
                {
                    "title": {"id": "Buat kompos rumah", "en": "Make home compost"},
                    "description": {
                        "id": "Campurkan sisa makanan dengan daun kering di wadah kompos.",
                        "en": "Mix food scraps with dry leaves in a compost bin.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Pupuk tanaman", "en": "Plant fertilizer"},
                    "description": {
                        "id": "Gunakan kompos yang sudah matang untuk tanaman pot.",
                        "en": "Use mature compost for potted plants.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Eco-enzyme", "en": "Eco-enzyme"},
                    "description": {
                        "id": "Fermentasi sisa buah dengan gula dan air selama tiga bulan.",
                        "en": "Ferment fruit scraps with sugar and water for three months.",
                    },
                    "difficulty": "sedang",
                },
            ],
        },
        "anorganik_guna_ulang": {
            "item": {"id": "Botol Kaca", "en": "Glass Bottle"},
            "reason": {
                "id": "Botol kaca masih utuh dan bisa digunakan kembali tanpa diproses ulang.",
                "en": "The glass bottle is still intact and can be reused without reprocessing.",
            },
            "ideas": [
                {
                    "title": {"id": "Vas bunga", "en": "Flower vase"},
                    "description": {
                        "id": "Bersihkan botol lalu gunakan sebagai vas bunga.",
                        "en": "Clean the bottle and use it as a flower vase.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Lampu hias", "en": "Decorative lamp"},
                    "description": {
                        "id": "Masukkan lampu LED kecil ke dalam botol untuk lampu hias.",
                        "en": "Place a small LED string inside for a decorative lamp.",
                    },
                    "difficulty": "sedang",
                },
                {
                    "title": {"id": "Wadah bumbu", "en": "Spice jar"},
                    "description": {
                        "id": "Gunakan botol bersih untuk menyimpan bumbu dapur.",
                        "en": "Use the clean bottle to store kitchen spices.",
                    },
                    "difficulty": "mudah",
                },
            ],
        },
        "anorganik_daur_ulang": {
            "item": {"id": "Botol Plastik PET", "en": "PET Plastic Bottle"},
            "reason": {
                "id": "Plastik PET sulit terurai tetapi bisa didaur ulang menjadi produk baru.",
                "en": "PET plastic is hard to decompose but can be recycled into new products.",
            },
            "ideas": [
                {
                    "title": {"id": "Pot tanaman dari botol", "en": "Planter from a bottle"},
                    "description": {
                        "id": "Potong botol menjadi dua, lubangi bagian bawah, lalu tanam bibit.",
                        "en": "Cut the bottle in half, add drainage holes, then plant a seedling.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Tempat pensil", "en": "Pencil holder"},
                    "description": {
                        "id": "Potong bagian atas botol dan hias sesuai selera.",
                        "en": "Cut the top of the bottle and decorate it.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Setor ke bank sampah", "en": "Drop at a waste bank"},
                    "description": {
                        "id": "Pisahkan botol bersih dan setorkan ke bank sampah terdekat.",
                        "en": "Separate clean bottles and drop them at a nearby waste bank.",
                    },
                    "difficulty": "mudah",
                },
            ],
        },
        "b3": {
            "item": {"id": "Baterai Bekas", "en": "Used Battery"},
            "reason": {
                "id": "Baterai mengandung logam berat dan termasuk limbah B3 yang berbahaya.",
                "en": "Batteries contain heavy metals and are hazardous B3 waste.",
            },
            "ideas": [
                {
                    "title": {
                        "id": "Kumpulkan di wadah khusus",
                        "en": "Collect in a dedicated box",
                    },
                    "description": {
                        "id": "Simpan baterai bekas di wadah tertutup agar tidak bocor.",
                        "en": "Store used batteries in a closed container to prevent leaks.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Setor ke drop point B3", "en": "Drop at a B3 point"},
                    "description": {
                        "id": "Cari drop point limbah B3 atau bank sampah yang menerima baterai.",
                        "en": "Find a B3 drop point or a waste bank that accepts batteries.",
                    },
                    "difficulty": "sedang",
                },
                {
                    "title": {
                        "id": "Jangan campur sampah biasa",
                        "en": "Keep out of regular waste",
                    },
                    "description": {
                        "id": "Jangan membuang baterai ke tempat sampah rumah tangga.",
                        "en": "Do not throw batteries into household waste.",
                    },
                    "difficulty": "mudah",
                },
            ],
        },
        "residu": {
            "item": {"id": "Puntung Rokok", "en": "Cigarette Butt"},
            "reason": {
                "id": "Puntung rokok sulit didaur ulang dan termasuk sampah residu.",
                "en": "Cigarette butts are hard to recycle and count as residual waste.",
            },
            "ideas": [
                {
                    "title": {"id": "Buang ke tempat residu", "en": "Put in residual waste"},
                    "description": {
                        "id": "Buang ke tempat sampah residu yang tertutup.",
                        "en": "Dispose of it in a closed residual waste bin.",
                    },
                    "difficulty": "mudah",
                },
                {
                    "title": {"id": "Kurangi konsumsi", "en": "Reduce consumption"},
                    "description": {
                        "id": "Kurangi kebiasaan merokok untuk mengurangi sampah residu.",
                        "en": "Reduce smoking to cut residual waste.",
                    },
                    "difficulty": "sulit",
                },
                {
                    "title": {"id": "Bawa wadah pribadi", "en": "Carry a personal container"},
                    "description": {
                        "id": "Bawa wadah kecil untuk menampung sampah saat bepergian.",
                        "en": "Carry a small container for waste while traveling.",
                    },
                    "difficulty": "mudah",
                },
            ],
        },
    }
    result = samples[category]
    result["category"] = category
    result["confidence"] = round(confidence, 2)
    result["material"] = _MOCK_MATERIAL[category]
    result["detected_text"] = _MOCK_TEXT[category]
    result["objects"] = [
        {
            "item": result["item"],
            "category": category,
            "confidence": round(confidence, 3),
            "material": _MOCK_MATERIAL[category],
            "recyclability": _RECYCLABILITY_BY_CATEGORY.get(category, "residual"),
            "recyclability_note": _l(
                "Perkiraan mode offline berdasarkan dataset lokal.",
                "Offline estimate based on the local dataset.",
            ),
            "detected_text": _MOCK_TEXT[category],
            "text_confidence": 0.9 if _MOCK_TEXT[category] else 0.0,
            "bounding_box": {"x": 0.15, "y": 0.15, "width": 0.7, "height": 0.7},
        }
    ]
    for idea, details in zip(
        result["ideas"], _MOCK_DETAILS[category], strict=False
    ):
        idea.update(details)
    return result
