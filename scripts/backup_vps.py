"""Ambil backup EarthGoGreen dari VPS ke PC pengembangan.

    python scripts/backup_vps.py list
    python scripts/backup_vps.py pull            # backup terbaru
    python scripts/backup_vps.py pull --count 3  # tiga backup terbaru

Kredensial dari environment: VPS_HOST, VPS_PORT, VPS_USER, VPS_PASSWORD/VPS_KEY.
Butuh paramiko (`pip install paramiko`).
"""

from __future__ import annotations

import argparse
import hashlib
import os
import posixpath
import sys
from pathlib import Path

import paramiko

REMOTE_DIR = "/data/backups"
LOCAL_DIR = Path(__file__).resolve().parent.parent / "backups"


def _connect() -> paramiko.SSHClient:
    password = os.environ.get("VPS_PASSWORD")
    key_path = os.environ.get("VPS_KEY") or str(Path.home() / ".ssh" / "id_ed25519")
    host = os.environ.get("VPS_HOST", "").strip()
    port = os.environ.get("VPS_PORT", "").strip()
    if not host or not port:
        raise SystemExit("Set VPS_HOST dan VPS_PORT sebelum menjalankan skrip ini.")
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    kwargs: dict[str, object] = {
        "hostname": host,
        "port": int(port),
        "username": os.environ.get("VPS_USER", "root"),
        "timeout": 30,
        "banner_timeout": 30,
        "auth_timeout": 30,
        "look_for_keys": False,
        "allow_agent": False,
    }
    if password:
        kwargs["password"] = password
    else:
        kwargs["key_filename"] = key_path
    client.connect(**kwargs)
    return client


def _list(sftp: paramiko.SFTPClient) -> list[tuple[str, int, int]]:
    items: list[tuple[str, int, int]] = []
    for entry in sftp.listdir_attr(REMOTE_DIR):
        if not entry.filename.endswith(".tar.gz"):
            continue
        items.append((entry.filename, entry.st_size, int(entry.st_mtime or 0)))
    return sorted(items, key=lambda item: item[2], reverse=True)


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["list", "pull"])
    parser.add_argument("--count", type=int, default=1)
    args = parser.parse_args()

    client = _connect()
    try:
        with client.open_sftp() as sftp:
            items = _list(sftp)
            if not items:
                print("belum ada backup di server")
                return 1

            if args.action == "list":
                for name, size, mtime in items[:10]:
                    print(f"{name}  {size / 1024:.0f} KiB  epoch={mtime}")
                return 0

            LOCAL_DIR.mkdir(parents=True, exist_ok=True)
            for name, size, _ in items[: max(1, args.count)]:
                target = LOCAL_DIR / name
                print(f"unduh {name} ({size / 1024:.0f} KiB)...")
                sftp.get(posixpath.join(REMOTE_DIR, name), str(target))
                remote_sum = posixpath.join(REMOTE_DIR, name + ".sha256")
                try:
                    with sftp.open(remote_sum) as handle:
                        expected = handle.read().decode().split()[0].strip()
                except OSError:
                    expected = ""
                actual = _sha256(target)
                if expected and expected != actual:
                    target.unlink(missing_ok=True)
                    print(f"  checksum beda! dihapus: {name}", file=sys.stderr)
                    return 2
                print(f"  ok -> {target} ({actual[:16]}...)")
        return 0
    finally:
        client.close()


if __name__ == "__main__":
    raise SystemExit(main())
