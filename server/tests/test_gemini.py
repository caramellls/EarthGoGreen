"""Test normalisasi hasil AI: multi-objek, OCR per objek, recyclability, bbox."""

from __future__ import annotations

import pytest

from app.services.gemini import AIServiceError, _validate


def _l(id_text: str, en_text: str) -> dict[str, str]:
    return {"id": id_text, "en": en_text}


def _base_result(**overrides):
    payload = {
        "item": _l("Botol plastik", "Plastic bottle"),
        "category": "anorganik_daur_ulang",
        "confidence": 0.92,
        "material": _l("PET", "PET"),
        "detected_text": "",
        "reason": _l("Botol bening berlabel PET 1.", "Clear bottle labelled PET 1."),
        "objects": [
            {
                "item": _l("Botol plastik", "Plastic bottle"),
                "category": "anorganik_daur_ulang",
                "confidence": 0.94,
                "material": _l("PET", "PET"),
                "recyclability": "recyclable",
                "recyclability_note": _l("Bisa didaur ulang.", "Recyclable."),
                "detected_text": "PET 1 600ml",
                "text_confidence": 0.88,
                "bounding_box": {"x": 100, "y": 200, "width": 300, "height": 500},
            },
            {
                "item": _l("Kaleng aluminium", "Aluminium can"),
                "category": "anorganik_daur_ulang",
                "confidence": 0.81,
                "material": _l("Aluminium", "Aluminium"),
                "recyclability": "recyclable",
                "recyclability_note": _l("Kaleng logam.", "Metal can."),
                "detected_text": "ALUMINIUM 330ml",
                "text_confidence": 0.65,
            },
        ],
        "ideas": [
            {
                "title": _l("Vas bunga", "Flower vase"),
                "description": _l("Potong botol.", "Cut the bottle."),
                "difficulty": "mudah",
                "tools": [_l("Gunting", "Scissors"), _l("Penggaris", "Ruler")],
                "materials": [_l("Botol", "Bottle"), _l("Cat", "Paint")],
                "steps": [
                    {
                        "title": _l("Potong", "Cut"),
                        "description": _l("Potong bagian atas.", "Cut the top."),
                    }
                ],
                "safety": _l("Hati-hati gunting.", "Mind the scissors."),
            },
            {
                "title": _l("Pot tanaman", "Planter"),
                "description": _l("Isi tanah.", "Add soil."),
                "difficulty": "mudah",
                "tools": [_l("Gunting", "Scissors"), _l("Pisau", "Knife")],
                "materials": [_l("Botol", "Bottle"), _l("Tanah", "Soil")],
                "steps": [
                    {
                        "title": _l("Potong", "Cut"),
                        "description": _l("Buat lubang.", "Make holes."),
                    }
                ],
                "safety": _l("Cuci tangan.", "Wash hands."),
            },
            {
                "title": _l("Lampu hias", "Decorative lamp"),
                "description": _l("Masukkan lampu.", "Insert a light."),
                "difficulty": "sedang",
                "tools": [_l("Gunting", "Scissors"), _l("Lem", "Glue")],
                "materials": [_l("Botol", "Bottle"), _l("Lampu LED", "LED light")],
                "steps": [
                    {
                        "title": _l("Potong", "Cut"),
                        "description": _l("Potong sisi.", "Cut the side."),
                    }
                ],
                "safety": _l("Jangan dekat api.", "Keep away from fire."),
            },
        ],
    }
    payload.update(overrides)
    return payload


def test_validate_keeps_per_object_fields_and_normalizes_bbox():
    result = _validate(_base_result())
    assert len(result["objects"]) == 2
    first, second = result["objects"]

    assert first["item"] == {"id": "Botol plastik", "en": "Plastic bottle"}
    assert first["recyclability"] == "recyclable"
    assert first["text_confidence"] == pytest.approx(0.88)
    # Skala 0..1000 dari model dikonversi ke koordinat relatif 0..1.
    assert first["bounding_box"] == {"x": 0.1, "y": 0.2, "width": 0.3, "height": 0.5}
    # Objek tanpa bounding box tetap valid (opsional).
    assert "bounding_box" not in second

    # OCR per objek terpisah dan digabung ke detected_text tingkat atas.
    assert first["detected_text"] == "PET 1 600ml"
    assert second["detected_text"] == "ALUMINIUM 330ml"
    assert result["detected_text"] == "PET 1 600ml | ALUMINIUM 330ml"


def test_validate_rejects_invalid_bbox_and_caps_dimensions():
    payload = _base_result()
    payload["objects"][0]["bounding_box"] = {
        "x": 0.8,
        "y": 0.8,
        "width": 0.9,
        "height": 0.9,
    }
    payload["objects"][1]["bounding_box"] = {"x": -1, "y": 0, "width": 0.2, "height": 0.2}
    result = _validate(payload)
    first, second = result["objects"]
    box = first["bounding_box"]
    assert box is not None
    assert box["x"] == 0.8 and box["y"] == 0.8
    assert box["width"] == pytest.approx(0.2)
    assert box["height"] == pytest.approx(0.2)
    assert "bounding_box" not in second


def test_validate_falls_back_when_objects_missing_or_invalid():
    payload = _base_result(objects=[], detected_text="PET 1")
    result = _validate(payload)
    assert len(result["objects"]) == 1
    fallback = result["objects"][0]
    assert fallback["item"] == result["item"]
    assert fallback["category"] == "anorganik_daur_ulang"
    assert fallback["recyclability"] == "recyclable"
    assert result["detected_text"] == "PET 1"


def test_validate_infers_recyclability_from_category():
    payload = _base_result()
    payload["objects"][0]["recyclability"] = "tidak tahu"
    payload["objects"][0]["category"] = "b3"
    result = _validate(payload)
    assert result["objects"][0]["recyclability"] == "hazardous"


def test_validate_accepts_short_idea_lists_for_non_waste_photos():
    # Foto kosong/non-sampah: model boleh mengembalikan 1 ide "tidak ada objek".
    payload = _base_result(ideas=_base_result()["ideas"][:1])
    result = _validate(payload)
    assert len(result["ideas"]) == 1

    empty = _base_result(ideas=[])
    result = _validate(empty)
    assert result["ideas"] == []


def test_validate_requires_valid_category_and_idea_format():
    bad_category = _base_result(category="plastik")
    with pytest.raises(AIServiceError):
        _validate(bad_category)
    bad_ideas = _base_result(ideas="tiga ide")
    with pytest.raises(AIServiceError):
        _validate(bad_ideas)
    too_many = _base_result(ideas=_base_result()["ideas"] * 3)
    assert len(_validate(too_many)["ideas"]) == 5
