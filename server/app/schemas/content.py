from __future__ import annotations

from pydantic import BaseModel


class CategoryOut(BaseModel):
    slug: str
    name: str
    description: str
    examples: list[str]
    environmental_impact: str
    disposal_tips: str
    color_hex: str
    icon: str
    source_name: str | None = None
    source_url: str | None = None


class ArticleListItem(BaseModel):
    id: str
    category: str
    slug: str
    title: str
    summary: str
    source_name: str | None = None
    source_url: str | None = None


class ArticleSection(BaseModel):
    heading: str
    paragraphs: list[str] = []
    tips: list[str] = []


class ArticleOut(ArticleListItem):
    body: list[ArticleSection] = []


class TutorialListItem(BaseModel):
    id: str
    category: str
    title: str
    summary: str
    difficulty: str
    duration_minutes: int
    points_reward: int


class TutorialStep(BaseModel):
    title: str
    description: str


class TutorialOut(TutorialListItem):
    tools: list[str] = []
    materials: list[str] = []
    steps: list[TutorialStep] = []
    source_name: str | None = None
    source_url: str | None = None


class TutorialCompleteResponse(BaseModel):
    completed: bool
    points_awarded: int
    points_balance: int
    message: str
