from __future__ import annotations

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_current_user
from app.api.serializers import article_out, category_out, tutorial_out
from app.core.errors import AppError
from app.core.i18n import request_locale
from app.db.session import get_db
from app.models.content import EducationArticle, Tutorial, TutorialCompletion, WasteCategory
from app.models.user import User
from app.schemas.content import TutorialCompleteResponse
from app.services.challenges import update_progress
from app.services.points import award_points

router = APIRouter(tags=["content"])


@router.get("/waste-categories")
async def list_categories(request: Request, db: AsyncSession = Depends(get_db)) -> dict:
    locale = request_locale(request)
    categories = (await db.scalars(select(WasteCategory).order_by(WasteCategory.sort_order))).all()
    return {"data": [category_out(category, locale) for category in categories]}


@router.get("/waste-categories/{slug}")
async def get_category(slug: str, request: Request, db: AsyncSession = Depends(get_db)) -> dict:
    category = await db.get(WasteCategory, slug)
    if not category:
        raise AppError(404, "NOT_FOUND", "Kategori tidak ditemukan.")
    return {"data": category_out(category, request_locale(request))}


@router.get("/education")
async def list_education(
    request: Request,
    db: AsyncSession = Depends(get_db),
    category: str | None = Query(default=None),
    q: str | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=50),
    offset: int = Query(default=0, ge=0),
) -> dict:
    locale = request_locale(request)
    articles = (
        await db.scalars(
            select(EducationArticle)
            .where(EducationArticle.is_published.is_(True))
            .order_by(EducationArticle.sort_order, EducationArticle.created_at.desc())
        )
    ).all()

    filtered = []
    for article in articles:
        if category and article.category != category:
            continue
        if q:
            haystack = " ".join(
                [
                    str(article.title.get("id", "")),
                    str(article.title.get("en", "")),
                    str(article.summary.get("id", "")),
                    str(article.summary.get("en", "")),
                ]
            ).lower()
            if q.lower() not in haystack:
                continue
        filtered.append(article)

    total = len(filtered)
    page = filtered[offset : offset + limit]
    next_cursor = str(offset + limit) if offset + limit < total else None
    return {
        "data": [article_out(article, locale) for article in page],
        "meta": {"total": total, "next_cursor": next_cursor},
    }


@router.get("/education/{slug}")
async def get_education(slug: str, request: Request, db: AsyncSession = Depends(get_db)) -> dict:
    article = await db.scalar(select(EducationArticle).where(EducationArticle.slug == slug))
    if not article or not article.is_published:
        raise AppError(404, "NOT_FOUND", "Artikel tidak ditemukan.")
    return {"data": article_out(article, request_locale(request), include_body=True)}


@router.get("/tutorials")
async def list_tutorials(
    request: Request,
    db: AsyncSession = Depends(get_db),
    category: str | None = Query(default=None),
    difficulty: str | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=50),
    offset: int = Query(default=0, ge=0),
) -> dict:
    locale = request_locale(request)
    filters = [Tutorial.is_published.is_(True)]
    if category:
        filters.append(Tutorial.category == category)
    if difficulty:
        filters.append(Tutorial.difficulty == difficulty)

    total = await db.scalar(select(func.count(Tutorial.id)).where(*filters)) or 0
    tutorials = (
        await db.scalars(
            select(Tutorial)
            .where(*filters)
            .order_by(Tutorial.created_at)
            .offset(offset)
            .limit(limit)
        )
    ).all()
    next_cursor = str(offset + limit) if offset + limit < total else None
    return {
        "data": [tutorial_out(tutorial, locale) for tutorial in tutorials],
        "meta": {"total": total, "next_cursor": next_cursor},
    }


@router.get("/tutorials/{tutorial_id}")
async def get_tutorial(
    tutorial_id: str, request: Request, db: AsyncSession = Depends(get_db)
) -> dict:
    tutorial = await db.get(Tutorial, tutorial_id)
    if not tutorial or not tutorial.is_published:
        raise AppError(404, "NOT_FOUND", "Tutorial tidak ditemukan.")
    return {"data": tutorial_out(tutorial, request_locale(request), include_details=True)}


@router.post("/tutorials/{tutorial_id}/complete", response_model=TutorialCompleteResponse)
async def complete_tutorial(
    tutorial_id: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> TutorialCompleteResponse:
    tutorial = await db.get(Tutorial, tutorial_id)
    if not tutorial or not tutorial.is_published:
        raise AppError(404, "NOT_FOUND", "Tutorial tidak ditemukan.")

    existing = await db.scalar(
        select(TutorialCompletion).where(
            TutorialCompletion.user_id == user.id,
            TutorialCompletion.tutorial_id == tutorial.id,
        )
    )
    if existing:
        return TutorialCompleteResponse(
            completed=True,
            points_awarded=0,
            points_balance=user.points_balance,
            message="Tutorial ini sudah pernah diselesaikan.",
        )

    db.add(TutorialCompletion(user_id=user.id, tutorial_id=tutorial.id))
    awarded = await award_points(
        db, user, tutorial.points_reward, "tutorial", "tutorial", tutorial.id
    )
    await update_progress(db, user, tutorial_completed=True)
    await db.commit()
    await db.refresh(user)
    return TutorialCompleteResponse(
        completed=True,
        points_awarded=tutorial.points_reward if awarded else 0,
        points_balance=user.points_balance,
        message="Tutorial selesai. Poin ditambahkan!",
    )
