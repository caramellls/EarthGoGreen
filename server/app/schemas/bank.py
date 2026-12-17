from __future__ import annotations

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field


class BankOut(BaseModel):
    id: str
    name: str
    address: str | None
    city: str | None
    province: str | None
    kelurahan: str | None
    kecamatan: str | None
    latitude: float | None
    longitude: float | None
    phone: str | None
    opening_hours: str | None
    bank_type: str
    status: str
    verification: str
    is_verified: bool
    source: str
    source_url: str | None
    external_id: str | None
    last_verified_at: datetime | None
    distance_km: float | None = None


class BankSourceOut(BaseModel):
    key: str
    label: str
    count: int
    official: bool
    url: str | None = None


class BankReportIn(BaseModel):
    reason: Literal[
        "closed",
        "wrong_address",
        "wrong_location",
        "duplicate",
        "not_found",
        "other",
    ]
    note: str | None = Field(default=None, max_length=500)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
