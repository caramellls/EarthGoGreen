"""Deploy folder server + content ke VPS EarthGoGreen.

Membungkus alur manual di docs/deploy-vps.md: paket -> upload -> extract ->
pip install -> restart watchdog.

Kredensial diambil dari environment (tidak pernah ditulis ke repo):

    VPS_HOST      host VPS (wajib diisi)
    VPS_PORT      port SSH (wajib diisi)
    VPS_USER      default root
    VPS_PASSWORD  password SSH (atau pakai VPS_KEY)
    VPS_KEY       path private key, default ~/.ssh/id_ed25519

Contoh:

    $env:VPS_HOST = "<host-vps>"
    $env:VPS_PORT = "<port-ssh>"
    $env:VPS_PASSWORD = "..."
    server\\.venv\\Scripts\\python.exe scripts\\deploy_vps.py

Butuh paramiko: `pip install paramiko`.
"""

from __future__ import annotations

import argparse
import os
import sys
import tarfile
import tempfile
import time
from pathlib import Path

import paramiko

ROOT = Path(__file__).resolve().parent.parent
REMOTE_ROOT = "/opt/earthgogreen"
REMOTE_TMP = "/tmp/earthgogreen-deploy.tar.gz"

EXCLUDED_DIRS = {
    ".venv",
    "__pycache__",
    ".pytest_cache",
    ".ruff_cache",
    "build",
    "earthgogreen_api.egg-info",
    "uploads",
    "avatars",
}
EXCLUDED_FILES = {".env", "earthgogreen.db"}
EXCLUDED_SUFFIXES = {".pyc", ".pyo"}

REMOTE_SCRIPT = f"""
set -e
mkdir -p {REMOTE_ROOT} /data/uploads /data/avatars /data/help /var/log
if [ -x {REMOTE_ROOT}/backup.sh ]; then
  {REMOTE_ROOT}/backup.sh >>/var/log/backup.log 2>&1 || true
fi
tar -xzf {REMOTE_TMP} -C {REMOTE_ROOT}
rm -f {REMOTE_TMP}
if ! grep -q '^HELP_DIR=' {REMOTE_ROOT}/server/.env 2>/dev/null; then
  echo 'HELP_DIR=/data/help' >> {REMOTE_ROOT}/server/.env
fi
cd {REMOTE_ROOT}/server
{REMOTE_ROOT}/venv/bin/pip install . -q
pkill -f "watchdog.sh" 2>/dev/null || true
pkill -f "uvicorn app.main:app" 2>/dev/null || true
sleep 2
nohup {REMOTE_ROOT}/watchdog.sh >/var/log/watchdog.log 2>&1 &
sleep 8
{REMOTE_ROOT}/status.sh
"""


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


def _skip(path: Path) -> bool:
    if path.name in EXCLUDED_FILES or path.suffix in EXCLUDED_SUFFIXES:
        return True
    return any(part in EXCLUDED_DIRS for part in path.relative_to(ROOT).parts)


def build_archive(target: Path) -> int:
    count = 0
    with tarfile.open(target, "w:gz") as tar:
        for folder in ("server", "content"):
            base = ROOT / folder
            if not base.exists():
                continue
            for path in sorted(base.rglob("*")):
                if _skip(path):
                    continue
                tar.add(path, arcname=str(path.relative_to(ROOT)), recursive=False)
                count += 1
    return count


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--skip-install", action="store_true", help="jangan pip install di server")
    parser.add_argument("--keep-running", action="store_true", help="jangan restart layanan")
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        archive = Path(tmp) / "earthgogreen-deploy.tar.gz"
        count = build_archive(archive)
        size = archive.stat().st_size
        print(f"paket: {count} file, {size / 1024:.0f} KiB")

        client = _connect()
        try:
            print("upload...")
            with client.open_sftp() as sftp:
                sftp.put(str(archive), REMOTE_TMP)

            if args.skip_install and args.keep_running:
                print("selesai (tanpa install/restart).")
                return 0

            script = REMOTE_SCRIPT
            if args.skip_install:
                script = script.replace(f"{REMOTE_ROOT}/venv/bin/pip install . -q", "true")
            if args.keep_running:
                script = script.split('pkill -f "watchdog.sh"')[0]

            # Dijalankan dari file, bukan inline `bash -lc`, supaya `pkill -f`
            # tidak mencocokkan command line script itu sendiri.
            remote_script = "/tmp/earthgogreen-deploy.sh"
            with client.open_sftp() as sftp, sftp.open(remote_script, "w") as handle:
                handle.write(script)

            started = time.time()
            print("deploy...")
            _, stdout, stderr = client.exec_command(f"bash {remote_script}", timeout=900)
            sys.stdout.write(stdout.read().decode(errors="replace"))
            sys.stderr.write(stderr.read().decode(errors="replace"))
            code = stdout.channel.recv_exit_status()
            print(f"selesai dalam {time.time() - started:.1f}s (exit {code})")
            return code
        finally:
            client.close()


def _quote(text: str) -> str:
    return "'" + text.replace("'", "'\"'\"'") + "'"

if __name__ == "__main__":
    raise SystemExit(main())
