from __future__ import annotations

import hashlib
import io
import uuid
from pathlib import Path

from PIL import Image, ImageOps, UnidentifiedImageError

from app.core.config import settings
from app.core.errors import AppError


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _read_image(data: bytes, max_mb: int) -> Image.Image:
    if len(data) > max_mb * 1024 * 1024:
        raise AppError(413, "IMAGE_TOO_LARGE", f"Ukuran gambar maksimal {max_mb} MB.")
    try:
        image = Image.open(io.BytesIO(data))
        image.load()
    except (UnidentifiedImageError, OSError) as exc:
        raise AppError(400, "UNSUPPORTED_IMAGE", "File gambar tidak valid.") from exc
    return image


def save_scan_image(data: bytes, user_id: str) -> tuple[str, str]:
    """Validate, re-encode and save a scan image. Returns (relative_path, sha256)."""
    digest = sha256_bytes(data)
    image = _read_image(data, settings.max_upload_mb)
    image = ImageOps.exif_transpose(image).convert("RGB")
    # Simpan resolusi lebih tinggi agar teks kecil tetap terbaca saat ditampilkan.
    image.thumbnail((1600, 1600), Image.Resampling.LANCZOS)

    now = __import__("datetime").datetime.now(__import__("datetime").timezone.utc)
    relative = Path(user_id) / f"{now:%Y}" / f"{now:%m}" / f"{uuid.uuid4().hex}.jpg"
    target = settings.upload_dir / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, format="JPEG", quality=90, optimize=True)
    return str(relative).replace("\\", "/"), digest


def save_avatar(data: bytes, user_id: str) -> str:
    image = _read_image(data, settings.max_avatar_mb)
    image = image.convert("RGB")

    # Center-crop to a square, then resize for a small profile image.
    width, height = image.size
    side = min(width, height)
    left = (width - side) // 2
    top = (height - side) // 2
    image = image.crop((left, top, left + side, top + side))
    image = image.resize((512, 512), Image.Resampling.LANCZOS)

    filename = f"{user_id}.jpg"
    target = settings.avatar_dir / filename
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, format="JPEG", quality=88, optimize=True)
    return filename


def delete_scan_image(relative_path: str) -> None:
    try:
        (settings.upload_dir / relative_path).unlink(missing_ok=True)
    except OSError:
        pass


def delete_avatar(filename: str | None) -> None:
    if not filename:
        return
    try:
        (settings.avatar_dir / filename).unlink(missing_ok=True)
    except OSError:
        pass


def scan_image_path(relative_path: str) -> Path:
    return settings.upload_dir / relative_path
