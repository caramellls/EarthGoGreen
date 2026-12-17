from __future__ import annotations

from collections.abc import AsyncIterator

from sqlalchemy import event
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.core.config import settings

connect_args = {}
if settings.database_url.startswith("sqlite"):
    connect_args = {"check_same_thread": False}

engine = create_async_engine(
    settings.database_url,
    echo=False,
    future=True,
    connect_args=connect_args,
)

if settings.database_url.startswith("sqlite"):

    @event.listens_for(engine.sync_engine, "connect")
    def _enable_sqlite_foreign_keys(dbapi_connection, _record) -> None:  # type: ignore[no-untyped-def]
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

SessionLocal = async_sessionmaker(engine, class_=AsyncSession, expire_on_commit=False)


async def get_db() -> AsyncIterator[AsyncSession]:
    async with SessionLocal() as session:
        yield session


async def init_db() -> None:
    from app.db.base import Base
    from app.models import (  # noqa: F401 - ensures all models are registered
        BankReport,
        BankSampah,
        Challenge,
        EducationArticle,
        Notification,
        PointsLedger,
        Scan,
        ScanIdea,
        ScrapeRun,
        Tutorial,
        TutorialCompletion,
        User,
        UserChallenge,
        WasteCategory,
    )

    async with engine.begin() as connection:
        await connection.run_sync(Base.metadata.create_all)
        if settings.database_url.startswith("sqlite"):
            await _upgrade_sqlite(connection)


async def _upgrade_sqlite(connection) -> None:  # type: ignore[no-untyped-def]
    """Additive migrations for databases created before a model change.

    ``create_all`` never alters existing tables, and this project deliberately
    keeps deployment light without Alembic. Each statement is safe to re-run.
    """
    from sqlalchemy import text

    additions = {
        "bank_sampah": {
            "kelurahan": "VARCHAR(80)",
            "kecamatan": "VARCHAR(80)",
            "bank_type": "VARCHAR(16)",
            "status": "VARCHAR(16)",
            "verification": "VARCHAR(16)",
            "last_verified_at": "DATETIME",
        },
        "scans": {
            "material": "JSON",
            "detected_text": "TEXT",
            "detections": "JSON",
        },
        "scan_ideas": {
            "tools": "JSON",
            "materials": "JSON",
            "steps": "JSON",
            "safety": "JSON",
        },
    }
    for table, columns in additions.items():
        rows = (await connection.execute(text(f"PRAGMA table_info({table})"))).fetchall()
        existing = {row[1] for row in rows}
        for name, sql_type in columns.items():
            if name not in existing:
                await connection.execute(
                    text(f"ALTER TABLE {table} ADD COLUMN {name} {sql_type}")
                )
