"""Uji keamanan langsung ke API publik EarthGoGreen.

    python scripts/security_check.py https://xxxx.trycloudflare.com
    python scripts/security_check.py https://xxxx.trycloudflare.com --keep

Skrip membuat dua akun uji sementara, memeriksa auth/token/upload/IDOR,
lalu menghapus akun tersebut (kecuali --keep). Butuh `httpx` dan `pillow`
(sudah ada di server/.venv).

Exit code 0 = semua pemeriksaan lulus.
"""

from __future__ import annotations

import argparse
import io
import uuid

import httpx
from PIL import Image

PASSWORD = "security-check-12345"
failures: list[str] = []


def check(label: str, response: httpx.Response, expected: int, contains: str = "") -> dict:
    ok = response.status_code == expected
    body = response.text[:160]
    if ok and contains and contains not in response.text:
        ok = False
    marker = "OK  " if ok else "GAGAL"
    print(f"[{marker}] {label}: {response.status_code} {body}")
    if not ok:
        failures.append(f"{label} (harus {expected}, dapat {response.status_code})")
    try:
        return response.json()
    except ValueError:
        return {}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", help="Base URL publik, mis. https://xxxx.trycloudflare.com")
    parser.add_argument("--keep", action="store_true", help="Jangan hapus akun uji")
    args = parser.parse_args()
    base = args.base.rstrip("/") + "/api/v1"

    client = httpx.Client(trust_env=False, timeout=90)
    demo = client.post(
        f"{base}/auth/login",
        json={"email": "demo@earthgogreen.app", "password": "demo12345"},
    )
    check("akun demo ditolak", demo, 401)
    check("docs produksi mati", client.get(args.base.rstrip("/") + "/docs"), 404)
    check(
        "kebijakan privasi tersedia",
        client.get(args.base.rstrip("/") + "/privacy"),
        200,
        "Kebijakan Privasi EarthGoGreen",
    )

    email = f"security-{uuid.uuid4().hex[:8]}@example.com"
    registered = client.post(
        f"{base}/auth/register",
        json={"name": "Security Check", "email": email, "password": PASSWORD},
    )
    auth = check("register akun uji", registered, 201)
    token = auth.get("access_token", "")
    headers = {"Authorization": f"Bearer {token}"}

    check("tanpa token ditolak", client.get(f"{base}/auth/me"), 401)
    check(
        "token diubah ditolak",
        client.get(f"{base}/auth/me", headers={"Authorization": f"Bearer {token[:-4]}AAAA"}),
        401,
    )
    check("login benar", client.post(f"{base}/auth/login", json={"email": email, "password": PASSWORD}), 200)

    fake = client.post(
        f"{base}/scans/analyze",
        headers=headers,
        files={"file": ("bukan.jpg", b"ini bukan gambar", "image/jpeg")},
    )
    check("upload palsu ditolak", fake, 400)

    buffer = io.BytesIO()
    Image.new("RGB", (72, 72), (70, 150, 90)).save(buffer, format="JPEG")
    scan = client.post(
        f"{base}/scans/analyze",
        headers=headers,
        files={"file": ("foto.jpg", buffer.getvalue(), "image/jpeg")},
    )
    scan_body = check("scan asli", scan, 200)
    scan_id = scan_body.get("id")

    other_email = f"security-{uuid.uuid4().hex[:8]}@example.com"
    other = client.post(
        f"{base}/auth/register",
        json={"name": "Security Other", "email": other_email, "password": PASSWORD},
    )
    other_auth = check("register akun kedua", other, 201)
    other_headers = {"Authorization": f"Bearer {other_auth.get('access_token', '')}"}

    if scan_id:
        check(
            "IDOR gambar lintas akun",
            client.get(f"{base}/scans/{scan_id}/image", headers=other_headers),
            404,
        )

    check("hapus akun", client.delete(f"{base}/users/me", headers=headers), 200)
    check("akun terhapus tidak bisa dipakai", client.get(f"{base}/auth/me", headers=headers), 401)
    if scan_id:
        check(
            "gambar ikut terhapus",
            client.get(f"{base}/scans/{scan_id}/image", headers=other_headers),
            404,
        )
    if not args.keep:
        client.delete(f"{base}/users/me", headers=other_headers)
        print("akun uji dihapus")
    else:
        print(f"akun uji dibiarkan: {email}, {other_email}")

    if failures:
        print("\nGAGAL:")
        for item in failures:
            print(f" - {item}")
        return 1
    print("\nSemua pemeriksaan keamanan lulus.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
