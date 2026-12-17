from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.gamification import PointsLedger
from app.models.user import User

LEVELS = [
    (1, "Seedling", 0),
    (2, "Sprout", 100),
    (3, "Sapling", 300),
    (4, "Tree", 700),
    (5, "Forest", 1500),
]


async def award_points(
    db: AsyncSession,
    user: User,
    delta: int,
    reason: str,
    ref_type: str,
    ref_id: str | None,
) -> bool:
    if delta <= 0:
        return False
    existing = await db.scalar(
        select(PointsLedger.id).where(
            PointsLedger.user_id == user.id,
            PointsLedger.reason == reason,
            PointsLedger.ref_type == ref_type,
            PointsLedger.ref_id == ref_id,
        )
    )
    if existing:
        return False
    db.add(
        PointsLedger(
            user_id=user.id,
            delta=delta,
            reason=reason,
            ref_type=ref_type,
            ref_id=ref_id,
        )
    )
    user.points_balance += delta
    await db.flush()
    return True


def level_info(balance: int) -> dict[str, object]:
    current = LEVELS[0]
    next_level: tuple[int, str, int] | None = None
    for level in LEVELS:
        if balance >= level[2]:
            current = level
        else:
            next_level = level
            break
    if next_level:
        span = next_level[2] - current[2]
        progress = (balance - current[2]) / span if span > 0 else 1.0
    else:
        progress = 1.0
    return {
        "level": current[0],
        "level_name": current[1],
        "current_level_min": current[2],
        "next_level_min": next_level[2] if next_level else None,
        "progress": round(max(0.0, min(1.0, progress)), 3),
    }
