from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, ConfigDict


class IdeaOut(BaseModel):
    id: str
    title: Any
    description: Any
    difficulty: str
    tools: list[Any] = []
    materials: list[Any] = []
    steps: list[Any] = []
    safety: Any | None = None
    tutorial_id: str | None = None


class BoundingBoxOut(BaseModel):
    x: float
    y: float
    width: float
    height: float


class ScanObjectOut(BaseModel):
    item: Any
    category: str
    confidence: float
    material: Any | None = None
    recyclability: str
    recyclability_note: Any | None = None
    detected_text: str | None = None
    text_confidence: float = 0.0
    bounding_box: BoundingBoxOut | None = None


class ScanOut(BaseModel):
    id: str
    status: str
    item: Any | None
    category: str | None
    confidence: float | None
    reason: Any | None
    material: Any | None = None
    detected_text: str | None = None
    objects: list[ScanObjectOut] = []
    image_url: str
    ideas: list[IdeaOut] = []
    points_awarded: int = 0
    source: str
    is_cached: bool = False
    created_at: datetime


class ScanListItem(BaseModel):
    id: str
    item: Any | None
    category: str | None
    confidence: float | None
    image_url: str
    source: str
    created_at: datetime


class ScanStats(BaseModel):
    total_scans: int
    by_category: dict[str, int]
    points_balance: int


class ScanListResponse(BaseModel):
    items: list[ScanListItem]
    next_cursor: str | None = None
    total: int


class CategoryCount(BaseModel):
    category: str
    count: int


class PageMeta(BaseModel):
    next_cursor: str | None = None
    total: int


class ApiList(BaseModel):
    model_config = ConfigDict(arbitrary_types_allowed=True)

    data: list[Any]
    meta: PageMeta
