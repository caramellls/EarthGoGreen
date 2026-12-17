"""SQLAlchemy models for EarthGoGreen.

Kept intentionally portable: JSON columns, string UUIDs and string enums
work on SQLite (local development) and PostgreSQL (production).
"""

from app.models.bank import BankReport, BankSampah, ScrapeRun
from app.models.content import EducationArticle, Tutorial, TutorialCompletion, WasteCategory
from app.models.gamification import Challenge, PointsLedger, UserChallenge
from app.models.notification import Notification
from app.models.scan import Scan, ScanIdea
from app.models.user import RefreshToken, User

__all__ = [
    "BankReport",
    "BankSampah",
    "Challenge",
    "EducationArticle",
    "Notification",
    "PointsLedger",
    "RefreshToken",
    "ScrapeRun",
    "Scan",
    "ScanIdea",
    "Tutorial",
    "TutorialCompletion",
    "User",
    "UserChallenge",
    "WasteCategory",
]
