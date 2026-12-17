from __future__ import annotations

from datetime import datetime
from typing import Any

from sqlalchemy import Boolean, DateTime, ForeignKey, Numeric, SmallInteger, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.types import JSON

from app.db.base import Base, utcnow
from app.models.user import uuid_str


class Scan(Base):
    __tablename__ = "scans"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), index=True, nullable=False
    )
    image_path: Mapped[str] = mapped_column(Text, nullable=False)
    image_hash: Mapped[str] = mapped_column(String(64), index=True, nullable=False)
    status: Mapped[str] = mapped_column(String(16), default="processing", nullable=False)
    item_name: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)
    category: Mapped[str | None] = mapped_column(String(32), nullable=True)
    confidence: Mapped[float | None] = mapped_column(Numeric(4, 3), nullable=True)
    ai_reason: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)
    ai_raw: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)
    material: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)
    detected_text: Mapped[str | None] = mapped_column(Text, nullable=True)
    detections: Mapped[list[dict[str, Any]] | None] = mapped_column(JSON, nullable=True)
    source: Mapped[str] = mapped_column(String(16), default="gemini", nullable=False)
    is_cached: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    ideas: Mapped[list[ScanIdea]] = relationship(
        "ScanIdea",
        back_populates="scan",
        cascade="all, delete-orphan",
        order_by="ScanIdea.sort_order",
    )


class ScanIdea(Base):
    __tablename__ = "scan_ideas"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    scan_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("scans.id", ondelete="CASCADE"), index=True, nullable=False
    )
    title: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)
    description: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)
    difficulty: Mapped[str] = mapped_column(String(16), default="mudah", nullable=False)
    tools: Mapped[list[Any] | None] = mapped_column(JSON, nullable=True)
    materials: Mapped[list[Any] | None] = mapped_column(JSON, nullable=True)
    steps: Mapped[list[Any] | None] = mapped_column(JSON, nullable=True)
    safety: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)
    tutorial_id: Mapped[str | None] = mapped_column(String(36), nullable=True)
    sort_order: Mapped[int] = mapped_column(SmallInteger, default=0, nullable=False)

    scan: Mapped[Scan] = relationship("Scan", back_populates="ideas")


__all__ = ["Scan", "ScanIdea"]
