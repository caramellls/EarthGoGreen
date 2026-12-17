from __future__ import annotations

from datetime import UTC, date, datetime

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.gamification import Challenge, UserChallenge
from app.models.user import User

TEMPLATES = [
    {
        "title": {"id": "Scan 3 sampah hari ini", "en": "Scan 3 items today"},
        "description": {
            "id": "Ambil foto dan kenali tiga sampah di sekitarmu.",
            "en": "Photograph and identify three waste items around you.",
        },
        "target_type": "scan_count",
        "target_value": 3,
        "points_reward": 20,
    },
    {
        "title": {"id": "Kenali sampah anorganik", "en": "Identify inorganic waste"},
        "description": {
            "id": "Scan dua sampah anorganik hari ini.",
            "en": "Scan two inorganic items today.",
        },
        "target_type": "category_scan_count",
        "target_value": 2,
        "points_reward": 20,
    },
    {
        "title": {"id": "Selesaikan satu tutorial", "en": "Finish one tutorial"},
        "description": {
            "id": "Pilih satu ide daur ulang dan selesaikan langkahnya.",
            "en": "Pick one recycling idea and complete its steps.",
        },
        "target_type": "tutorial_complete",
        "target_value": 1,
        "points_reward": 25,
    },
    {
        "title": {"id": "Scan sampah organik", "en": "Scan organic waste"},
        "description": {
            "id": "Cari dan scan satu sampah organik di rumah.",
            "en": "Find and scan one organic item at home.",
        },
        "target_type": "category_scan_count",
        "target_value": 1,
        "points_reward": 15,
    },
]


async def ensure_today_challenge(db: AsyncSession) -> Challenge:
    today = date.today()
    challenge = await db.scalar(select(Challenge).where(Challenge.challenge_date == today))
    if challenge:
        return challenge
    template = TEMPLATES[today.toordinal() % len(TEMPLATES)]
    challenge = Challenge(
        challenge_date=today,
        title=template["title"],
        description=template["description"],
        target_type=template["target_type"],
        target_value=template["target_value"],
        points_reward=template["points_reward"],
    )
    db.add(challenge)
    await db.flush()
    return challenge


async def get_or_create_user_challenge(
    db: AsyncSession, user: User, challenge: Challenge
) -> UserChallenge:
    user_challenge = await db.scalar(
        select(UserChallenge).where(
            UserChallenge.user_id == user.id,
            UserChallenge.challenge_id == challenge.id,
        )
    )
    if user_challenge:
        return user_challenge
    user_challenge = UserChallenge(user_id=user.id, challenge_id=challenge.id)
    db.add(user_challenge)
    await db.flush()
    return user_challenge


async def update_progress(
    db: AsyncSession,
    user: User,
    *,
    category: str | None = None,
    tutorial_completed: bool = False,
) -> None:
    challenge = await ensure_today_challenge(db)
    user_challenge = await get_or_create_user_challenge(db, user, challenge)

    matched = False
    if challenge.target_type == "scan_count" and category is not None:
        matched = True
    elif challenge.target_type == "category_scan_count" and category is not None:
        # This template targets inorganic/organic depending on the day.
        if challenge.title.get("id", "").lower().find("organik") >= 0:
            matched = category == "organik"
        else:
            matched = category in ("anorganik_guna_ulang", "anorganik_daur_ulang")
    elif challenge.target_type == "tutorial_complete" and tutorial_completed:
        matched = True

    if matched and user_challenge.progress < challenge.target_value:
        user_challenge.progress += 1
        if user_challenge.progress >= challenge.target_value:
            user_challenge.completed_at = datetime.now(UTC)
        await db.flush()
