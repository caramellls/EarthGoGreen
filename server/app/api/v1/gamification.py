from __future__ import annotations

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Request
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_current_user
from app.api.serializers import challenge_out
from app.core.errors import AppError
from app.core.i18n import request_locale
from app.db.session import get_db
from app.models.gamification import Challenge, PointsLedger, UserChallenge
from app.models.user import User
from app.schemas.gamification import ChallengeOut, ClaimResponse, LedgerOut, PointsOut
from app.services.challenges import ensure_today_challenge, get_or_create_user_challenge
from app.services.points import award_points, level_info

router = APIRouter(tags=["gamification"])


@router.get("/points", response_model=PointsOut)
async def points(user: User = Depends(get_current_user)) -> PointsOut:
    info = level_info(user.points_balance)
    return PointsOut(balance=user.points_balance, **info)


@router.get("/points/history")
async def points_history(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    limit: int = 50,
) -> dict:
    entries = (
        await db.scalars(
            select(PointsLedger)
            .where(PointsLedger.user_id == user.id)
            .order_by(PointsLedger.created_at.desc())
            .limit(min(limit, 100))
        )
    ).all()
    return {
        "data": [
            LedgerOut(
                id=entry.id,
                delta=entry.delta,
                reason=entry.reason,
                ref_type=entry.ref_type,
                ref_id=entry.ref_id,
                created_at=entry.created_at,
            )
            for entry in entries
        ]
    }


@router.get("/challenges/today", response_model=ChallengeOut)
async def today_challenge(
    request: Request,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ChallengeOut:
    challenge = await ensure_today_challenge(db)
    user_challenge = await get_or_create_user_challenge(db, user, challenge)
    await db.commit()
    return challenge_out(challenge, user_challenge, request_locale(request))


@router.post("/challenges/{challenge_id}/claim", response_model=ClaimResponse)
async def claim_challenge(
    challenge_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> ClaimResponse:
    challenge = await db.get(Challenge, challenge_id)
    if not challenge:
        raise AppError(404, "NOT_FOUND", "Tantangan tidak ditemukan.")
    user_challenge = await db.scalar(
        select(UserChallenge).where(
            UserChallenge.user_id == user.id,
            UserChallenge.challenge_id == challenge.id,
        )
    )
    if not user_challenge or not user_challenge.completed_at:
        raise AppError(400, "CHALLENGE_NOT_COMPLETED", "Tantangan belum selesai.")
    if user_challenge.claimed_at:
        return ClaimResponse(
            claimed=True,
            points_awarded=0,
            points_balance=user.points_balance,
            message="Hadiah tantangan sudah diklaim.",
        )
    awarded = await award_points(
        db, user, challenge.points_reward, "challenge", "challenge", challenge.id
    )
    user_challenge.claimed_at = datetime.now(UTC)
    await db.commit()
    await db.refresh(user)
    return ClaimResponse(
        claimed=True,
        points_awarded=challenge.points_reward if awarded else 0,
        points_balance=user.points_balance,
        message="Hadiah tantangan berhasil diklaim!",
    )
