from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel


class PointsOut(BaseModel):
    balance: int
    level: int
    level_name: str
    current_level_min: int
    next_level_min: int | None
    progress: float


class LedgerOut(BaseModel):
    id: str
    delta: int
    reason: str
    ref_type: str
    ref_id: str | None
    created_at: datetime


class ChallengeOut(BaseModel):
    id: str
    title: str
    description: str
    target_type: str
    target_value: int
    progress: int
    points_reward: int
    completed: bool
    claimed: bool


class ClaimResponse(BaseModel):
    claimed: bool
    points_awarded: int
    points_balance: int
    message: str
