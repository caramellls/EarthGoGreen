from __future__ import annotations

from typing import Any

from fastapi import Request


def request_locale(request: Request) -> str:
    """Pick id/en from Accept-Language, defaulting to Indonesian."""
    raw = request.headers.get("accept-language", "id")
    for chunk in raw.split(","):
        code = chunk.strip().split(";")[0].lower()
        if code.startswith("en"):
            return "en"
        if code.startswith("id"):
            return "id"
    return "id"


def pick(value: Any, locale: str = "id") -> Any:
    """Return the localized branch of a JSONB {id, en} value."""
    if isinstance(value, dict):
        return value.get(locale) or value.get("id") or value.get("en") or ""
    return value


def pick_list(values: Any, locale: str = "id") -> list[Any]:
    if not values:
        return []
    if isinstance(values, dict):
        values = [values]
    return [pick(item, locale) for item in values]


def localize_sections(sections: Any, locale: str = "id") -> list[dict[str, Any]]:
    if not isinstance(sections, list):
        return []
    localized: list[dict[str, Any]] = []
    for section in sections:
        if not isinstance(section, dict):
            continue
        localized.append(
            {
                "heading": pick(section.get("heading"), locale),
                "paragraphs": pick_list(section.get("paragraphs"), locale),
                "tips": pick_list(section.get("tips"), locale),
            }
        )
    return localized
