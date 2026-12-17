from __future__ import annotations

from typing import Any

from app.core.i18n import localize_sections, pick, pick_list
from app.models.content import EducationArticle, Tutorial, WasteCategory
from app.models.gamification import Challenge, UserChallenge
from app.models.scan import Scan
from app.models.user import User
from app.schemas.auth import UserOut
from app.schemas.bank import BankOut
from app.schemas.content import ArticleOut, CategoryOut, TutorialOut, TutorialStep
from app.schemas.gamification import ChallengeOut
from app.schemas.scan import IdeaOut, ScanListItem, ScanOut


def avatar_url(user: User) -> str | None:
    if not user.avatar_path:
        return None
    version = int(user.avatar_updated_at.timestamp()) if user.avatar_updated_at else 0
    return f"/api/v1/users/me/avatar?v={version}"


def user_out(user: User) -> UserOut:
    return UserOut(
        id=user.id,
        email=user.email,
        name=user.name,
        locale=user.locale,
        points_balance=user.points_balance,
        streak_days=user.streak_days,
        avatar_url=avatar_url(user),
        created_at=user.created_at,
    )


def scan_out(scan: Scan, points_awarded: int = 0) -> ScanOut:
    return ScanOut(
        id=scan.id,
        status=scan.status,
        item=scan.item_name,
        category=scan.category,
        confidence=float(scan.confidence) if scan.confidence is not None else None,
        reason=scan.ai_reason,
        material=scan.material,
        detected_text=scan.detected_text,
        objects=scan.detections or [],
        image_url=f"/api/v1/scans/{scan.id}/image",
        ideas=[
            IdeaOut(
                id=idea.id,
                title=idea.title,
                description=idea.description,
                difficulty=idea.difficulty,
                tools=idea.tools or [],
                materials=idea.materials or [],
                steps=idea.steps or [],
                safety=idea.safety,
                tutorial_id=idea.tutorial_id,
            )
            for idea in scan.ideas
        ],
        points_awarded=points_awarded,
        source=scan.source,
        is_cached=scan.is_cached,
        created_at=scan.created_at,
    )


def scan_list_item(scan: Scan) -> ScanListItem:
    return ScanListItem(
        id=scan.id,
        item=scan.item_name,
        category=scan.category,
        confidence=float(scan.confidence) if scan.confidence is not None else None,
        image_url=f"/api/v1/scans/{scan.id}/image",
        source=scan.source,
        created_at=scan.created_at,
    )


def category_out(category: WasteCategory, locale: str) -> CategoryOut:
    return CategoryOut(
        slug=category.slug,
        name=pick(category.name, locale),
        description=pick(category.description, locale),
        examples=pick_list(category.examples, locale),
        environmental_impact=pick(category.environmental_impact, locale),
        disposal_tips=pick(category.disposal_tips, locale),
        color_hex=category.color_hex,
        icon=category.icon,
        source_name=category.source_name,
        source_url=category.source_url,
    )


def article_out(article: EducationArticle, locale: str, include_body: bool = False) -> ArticleOut:
    payload: dict[str, Any] = {
        "id": article.id,
        "category": article.category,
        "slug": article.slug,
        "title": pick(article.title, locale),
        "summary": pick(article.summary, locale),
        "source_name": article.source_name,
        "source_url": article.source_url,
    }
    if include_body:
        payload["body"] = localize_sections(article.body, locale)
    return ArticleOut(**payload)


def tutorial_out(tutorial: Tutorial, locale: str, include_details: bool = False) -> TutorialOut:
    payload: dict[str, Any] = {
        "id": tutorial.id,
        "category": tutorial.category,
        "title": pick(tutorial.title, locale),
        "summary": pick(tutorial.summary, locale),
        "difficulty": tutorial.difficulty,
        "duration_minutes": tutorial.duration_minutes,
        "points_reward": tutorial.points_reward,
    }
    if include_details:
        payload["tools"] = pick_list(tutorial.tools, locale)
        payload["materials"] = pick_list(tutorial.materials, locale)
        payload["steps"] = [
            TutorialStep(
                title=pick(step.get("title"), locale),
                description=pick(step.get("description"), locale),
            )
            for step in (tutorial.steps or [])
            if isinstance(step, dict)
        ]
        payload["source_name"] = tutorial.source_name
        payload["source_url"] = tutorial.source_url
    return TutorialOut(**payload)


def challenge_out(
    challenge: Challenge, user_challenge: UserChallenge | None, locale: str
) -> ChallengeOut:
    return ChallengeOut(
        id=challenge.id,
        title=pick(challenge.title, locale),
        description=pick(challenge.description, locale),
        target_type=challenge.target_type,
        target_value=challenge.target_value,
        progress=user_challenge.progress if user_challenge else 0,
        points_reward=challenge.points_reward,
        completed=bool(user_challenge and user_challenge.completed_at),
        claimed=bool(user_challenge and user_challenge.claimed_at),
    )


def bank_out(bank: Any, distance_km: float | None = None) -> BankOut:
    return BankOut(
        id=bank.id,
        name=bank.name,
        address=bank.address,
        city=bank.city,
        province=bank.province,
        kelurahan=bank.kelurahan,
        kecamatan=bank.kecamatan,
        latitude=float(bank.latitude) if bank.latitude is not None else None,
        longitude=float(bank.longitude) if bank.longitude is not None else None,
        phone=bank.phone,
        opening_hours=bank.opening_hours,
        bank_type=bank.bank_type or "unknown",
        status=bank.status or "active",
        verification=bank.verification or "unverified",
        is_verified=bank.is_verified,
        source=bank.source,
        source_url=bank.source_url,
        external_id=bank.external_id,
        last_verified_at=bank.last_verified_at,
        distance_km=distance_km,
    )
