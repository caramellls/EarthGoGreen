"""Test keamanan backend: auth, token, rate limit, CORS, upload, akun."""

from __future__ import annotations

import io
import uuid

import httpx
import jwt
import pytest
from PIL import Image
from sqlalchemy import select

from app.core.config import settings
from app.core.http_guards import limiter
from app.core.security import create_access_token, hash_password
from app.db.seed import remove_legacy_demo_user
from app.db.session import SessionLocal, init_db
from app.main import app
from app.models.user import User

pytestmark = pytest.mark.asyncio


@pytest.fixture(autouse=True)
async def _reset_state():
    await init_db()
    limiter.reset()
    yield
    limiter.reset()


def _client() -> httpx.AsyncClient:
    return httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app),
        base_url="http://test",
    )


async def _register(client: httpx.AsyncClient, password: str = "rahasia12345") -> dict:
    email = f"user-{uuid.uuid4().hex[:10]}@example.com"
    response = await client.post(
        "/api/v1/auth/register",
        json={"name": "Test User", "email": email, "password": password},
    )
    assert response.status_code == 201, response.text
    return response.json()


async def test_register_login_me_and_password_hashed():
    async with _client() as client:
        auth = await _register(client)
        token = auth["access_token"]
        me = await client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {token}"})
        assert me.status_code == 200
        assert me.json()["email"] == auth["user"]["email"]

        # Password tidak boleh tersimpan plaintext.
        async with SessionLocal() as db:
            user = await db.scalar(select(User).where(User.email == auth["user"]["email"]))
            assert user is not None
            assert user.password_hash and user.password_hash.startswith("$argon2")

        # Email sama tidak bisa daftar dua kali.
        again = await client.post(
            "/api/v1/auth/register",
            json={
                "name": "Test User",
                "email": auth["user"]["email"],
                "password": "rahasia12345",
            },
        )
        assert again.status_code == 409

        # Login salah password â†’ 401 generik.
        wrong = await client.post(
            "/api/v1/auth/login",
            json={"email": auth["user"]["email"], "password": "salah12345"},
        )
        assert wrong.status_code == 401
        assert wrong.json()["error"]["code"] == "INVALID_CREDENTIALS"


async def test_tampered_and_wrong_type_tokens_rejected():
    async with _client() as client:
        auth = await _register(client)
        headers = {"Authorization": f"Bearer {auth['access_token']}"}
        assert (await client.get("/api/v1/auth/me", headers=headers)).status_code == 200

        # Signature diubah.
        tampered = auth["access_token"][:-4] + "AAAA"
        bad = await client.get(
            "/api/v1/auth/me", headers={"Authorization": f"Bearer {tampered}"}
        )
        assert bad.status_code == 401
        assert bad.json()["error"]["code"] == "INVALID_TOKEN"

        # Token dengan secret lain.
        forged = jwt.encode(
            {"sub": auth["user"]["id"], "type": "access", "exp": 9999999999},
            "secret-yang-salah-" + "y" * 40,
            algorithm="HS256",
        )
        forged_resp = await client.get(
            "/api/v1/auth/me", headers={"Authorization": f"Bearer {forged}"}
        )
        assert forged_resp.status_code == 401

        # Token kedaluwarsa.
        expired = jwt.encode(
            {"sub": auth["user"]["id"], "type": "access", "exp": 1},
            settings.jwt_secret,
            algorithm="HS256",
        )
        expired_resp = await client.get(
            "/api/v1/auth/me", headers={"Authorization": f"Bearer {expired}"}
        )
        assert expired_resp.status_code == 401
        assert expired_resp.json()["error"]["code"] == "TOKEN_EXPIRED"

        # Token bertipe lain (mis. refresh/signup) tidak boleh jadi access token.
        not_access = jwt.encode(
            {"sub": auth["user"]["id"], "type": "refresh", "exp": 9999999999},
            settings.jwt_secret,
            algorithm="HS256",
        )
        wrong_type = await client.get(
            "/api/v1/auth/me", headers={"Authorization": f"Bearer {not_access}"}
        )
        assert wrong_type.status_code == 401


async def test_refresh_token_rotation_and_logout_revocation():
    async with _client() as client:
        auth = await _register(client)
        first_refresh = auth["refresh_token"]

        refreshed = await client.post(
            "/api/v1/auth/refresh", json={"refresh_token": first_refresh}
        )
        assert refreshed.status_code == 200
        new_refresh = refreshed.json()["refresh_token"]
        assert new_refresh != first_refresh

        # Refresh token lama sudah dicabut.
        reused = await client.post(
            "/api/v1/auth/refresh", json={"refresh_token": first_refresh}
        )
        assert reused.status_code == 401

        logout = await client.post(
            "/api/v1/auth/logout", json={"refresh_token": new_refresh}
        )
        assert logout.status_code == 200
        after = await client.post("/api/v1/auth/refresh", json={"refresh_token": new_refresh})
        assert after.status_code == 401


async def test_google_invalid_token_rejected():
    async with _client() as client:
        response = await client.post(
            "/api/v1/auth/google", json={"id_token": "bukan-token-google-yang-valid"}
        )
        assert response.status_code == 401
        assert response.json()["error"]["code"] == "INVALID_GOOGLE_TOKEN"


async def test_login_rate_limited_with_retry_after():
    original = settings.rate_limit_auth_per_minute
    settings.rate_limit_auth_per_minute = 3
    try:
        async with _client() as client:
            for _ in range(3):
                response = await client.post(
                    "/api/v1/auth/login",
                    json={"email": "tidakada@example.com", "password": "apapun12345"},
                )
                assert response.status_code == 401
            blocked = await client.post(
                "/api/v1/auth/login",
                json={"email": "tidakada@example.com", "password": "apapun12345"},
            )
            assert blocked.status_code == 429
            assert blocked.json()["error"]["code"] == "RATE_LIMITED"
            assert int(blocked.headers["Retry-After"]) >= 1
    finally:
        settings.rate_limit_auth_per_minute = original
        limiter.reset()


async def test_security_headers_and_cors_strict():
    async with _client() as client:
        allowed = await client.get(
            "/api/v1/healthz", headers={"Origin": "https://app.earthgogreen.test"}
        )
        assert allowed.status_code == 200
        assert allowed.headers.get("x-content-type-options") == "nosniff"
        assert allowed.headers.get("x-frame-options") == "DENY"
        assert allowed.headers.get("cache-control") == "no-store"
        assert (
            allowed.headers.get("access-control-allow-origin")
            == "https://app.earthgogreen.test"
        )

        evil = await client.get(
            "/api/v1/healthz", headers={"Origin": "https://evil.example"}
        )
        assert "access-control-allow-origin" not in evil.headers

        # Wildcard CORS tidak dipakai.
        assert settings.cors_origin_list == ["https://app.earthgogreen.test"]


async def test_swagger_disabled_in_production():
    async with _client() as client:
        assert (await client.get("/docs")).status_code == 404
        assert (await client.get("/openapi.json")).status_code == 404
        root = (await client.get("/")).json()
        assert "docs" not in root


async def test_upload_rejects_non_image():
    async with _client() as client:
        auth = await _register(client)
        headers = {"Authorization": f"Bearer {auth['access_token']}"}
        bad = await client.post(
            "/api/v1/scans/analyze",
            headers=headers,
            files={"file": ("evil.jpg", b"bukan gambar sama sekali", "image/jpeg")},
        )
        assert bad.status_code == 400
        assert bad.json()["error"]["code"] == "UNSUPPORTED_IMAGE"


async def test_upload_accepts_image_and_delete_account_purges_data():
    async with _client() as client:
        auth = await _register(client)
        headers = {"Authorization": f"Bearer {auth['access_token']}"}

        buffer = io.BytesIO()
        Image.new("RGB", (64, 64), (60, 140, 80)).save(buffer, format="JPEG")
        scan = await client.post(
            "/api/v1/scans/analyze",
            headers=headers,
            files={"file": ("foto.jpg", buffer.getvalue(), "image/jpeg")},
        )
        assert scan.status_code == 200, scan.text
        scan_id = scan.json()["id"]

        # Pengguna lain tidak boleh mengakses scan ini.
        other = await _register(client)
        other_headers = {"Authorization": f"Bearer {other['access_token']}"}
        assert (
            await client.get(f"/api/v1/scans/{scan_id}/image", headers=other_headers)
        ).status_code == 404

        deleted = await client.delete("/api/v1/users/me", headers=headers)
        assert deleted.status_code == 200
        assert (
            await client.get("/api/v1/auth/me", headers=headers)
        ).status_code == 401

        # Cascade: scan ikut terhapus.
        async with SessionLocal() as db:
            user = await db.scalar(select(User).where(User.email == auth["user"]["email"]))
            assert user is None
        assert (
            await client.get(f"/api/v1/scans/{scan_id}/image", headers=other_headers)
        ).status_code == 404


async def test_privacy_policy_page_served():
    async with _client() as client:
        response = await client.get("/privacy")
        assert response.status_code == 200
        assert response.headers["content-type"].startswith("text/html")
        body = response.text
        assert "Kebijakan Privasi EarthGoGreen" in body
        assert "EarthGoGreen Privacy Policy" in body
        for heading in (
            "01. Introduction",
            "02. Information We Collect",
            "03. How We Collect Information",
            "04. How We Use Your Information",
            "05. Legal Basis for Processing",
            "06. Data Sharing and Disclosure",
            "07. Third-Party Services",
            "08. Data Storage and Security",
            "09. Data Retention",
            "10. International Data Transfers",
            "11. User Rights and Choices",
            "12. Children's Privacy",
            "13. Data Breach Notification",
            "14. Contact Information",
            "15. Changes to This Privacy Policy &amp; Effective Date",
        ):
            assert heading in body, heading
        assert "formulir <strong>Kontak</strong> di halaman <strong>Pengaturan (Settings)</strong>" in body
        assert "<strong>Contact</strong> form on the EarthGoGreen" in body
        assert "privacy@earthgogreen.app" not in body


async def test_support_ticket_saved_as_txt_in_help_folder():
    async with _client() as client:
        response = await client.post(
            "/api/v1/support",
            json={
                "email": "pengguna@example.com",
                "description": "Aplikasi crash saat membuka halaman riwayat scan di Android 14.",
                "locale": "id",
                "app_version": "1.6.0",
                "platform": "android",
            },
        )
        assert response.status_code == 201, response.text
        body = response.json()
        assert body["status"] == "received"
        ticket_id = body["ticket_id"]

        folder = settings.help_dir
        assert folder.is_dir()
        ticket = folder / f"{ticket_id}.txt"
        assert ticket.is_file()
        text = ticket.read_text(encoding="utf-8")
        assert "pengguna@example.com" in text
        assert "Aplikasi crash saat membuka halaman riwayat scan" in text
        assert "Versi App : 1.6.0" in text
        ticket.unlink()

        invalid = await client.post(
            "/api/v1/support",
            json={"email": "bukan-email", "description": "Deskripsi yang cukup panjang."},
        )
        assert invalid.status_code == 400
        assert invalid.json()["error"]["code"] == "INVALID_EMAIL"

        too_short = await client.post(
            "/api/v1/support",
            json={"email": "pengguna@example.com", "description": "singkat"},
        )
        assert too_short.status_code == 400
        assert too_short.json()["error"]["code"] == "DESCRIPTION_TOO_SHORT"


async def test_no_demo_account_after_cleanup():
    async with _client() as client:
        # Bersihkan kalau ada sisa, lalu pastikan login demo gagal.
        async with SessionLocal() as db:
            await remove_legacy_demo_user(db)
        response = await client.post(
            "/api/v1/auth/login",
            json={"email": "demo@earthgogreen.app", "password": "demo12345"},
        )
        assert response.status_code == 401


async def test_password_hash_verify_helper_roundtrip():
    hashed = hash_password("kata-sandi-panjang-123")
    assert hashed != "kata-sandi-panjang-123"
    assert hashed.startswith("$argon2")

    async with _client() as client:
        auth = await _register(client, password="kata-sandi-panjang-123")
        login = await client.post(
            "/api/v1/auth/login",
            json={"email": auth["user"]["email"], "password": "kata-sandi-panjang-123"},
        )
        assert login.status_code == 200


async def test_access_token_helper_contains_expected_claims():
    token = create_access_token("user-123")
    payload = jwt.decode(token, settings.jwt_secret, algorithms=["HS256"])
    assert payload["sub"] == "user-123"
    assert payload["type"] == "access"
    assert "exp" in payload
