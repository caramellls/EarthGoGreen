"""Konfigurasi test: environment produksi palsu + database SQLite sementara.

Harus dieksekusi sebelum `app` di-import supaya Settings membaca nilai ini,
bukan `server/.env`.
"""

from __future__ import annotations

import os
import tempfile
from pathlib import Path

_TMP = Path(tempfile.mkdtemp(prefix="earthgogreen-test-"))
_DB = _TMP / "test.db"

os.environ["ENVIRONMENT"] = "production"
os.environ["DATABASE_URL"] = f"sqlite+aiosqlite:///{_DB.as_posix()}"
os.environ["JWT_SECRET"] = "test-secret-" + "x" * 56
os.environ["CORS_ORIGINS"] = "https://app.earthgogreen.test"
os.environ["SEED_ON_STARTUP"] = "false"
os.environ["GEMINI_API_KEY"] = ""
os.environ["GOOGLE_CLIENT_IDS"] = "test-client.apps.googleusercontent.com"
os.environ["GOOGLE_CLOCK_SKEW_SECONDS"] = "120"
os.environ["RATE_LIMIT_ENABLED"] = "true"
os.environ["UPLOAD_DIR"] = str(_TMP / "uploads")
os.environ["AVATAR_DIR"] = str(_TMP / "avatars")
os.environ["HELP_DIR"] = str(_TMP / "help")
