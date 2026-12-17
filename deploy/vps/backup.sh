#!/usr/bin/env bash
# Backup aman EarthGoGreen: SQLite online backup + upload + avatar + .env.
#
# Pemakaian:
#   backup.sh              # buat backup sekarang
#   backup.sh --if-stale   # hanya kalau backup terakhir > BACKUP_INTERVAL detik
#
# Hasil: /data/backups/earthgogreen-<UTC>.tar.gz (+ .sha256)
set -euo pipefail

ROOT=/opt/earthgogreen
DATA_DIR=/data
BACKUP_DIR="${BACKUP_DIR:-/data/backups}"
KEEP_DAYS="${BACKUP_KEEP_DAYS:-14}"
BACKUP_INTERVAL="${BACKUP_INTERVAL:-21600}"
ENV_FILE="$ROOT/server/.env"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

newest=$(find "$BACKUP_DIR" -maxdepth 1 -name 'earthgogreen-*.tar.gz' -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -1 | cut -d' ' -f2- || true)
if [ "${1:-}" = "--if-stale" ] && [ -n "$newest" ]; then
  age=$(( $(date +%s) - $(stat -c %Y "$newest") ))
  if [ "$age" -lt "$BACKUP_INTERVAL" ]; then
    echo "backup terakhir $((age / 60)) menit lalu; dilewati"
    exit 0
  fi
fi

STAMP=$(date -u +%Y%m%d-%H%M%S)
ARCHIVE="$BACKUP_DIR/earthgogreen-$STAMP.tar.gz"

python3 - "$DATA_DIR" "$ARCHIVE" "$ENV_FILE" <<'PY'
import sqlite3
import sys
import tarfile
import tempfile
from pathlib import Path

data_dir = Path(sys.argv[1])
archive = Path(sys.argv[2])
env_file = Path(sys.argv[3])

with tempfile.TemporaryDirectory() as tmp:
    staging = Path(tmp)
    db = data_dir / "earthgogreen.db"
    if db.exists():
        source = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
        target = sqlite3.connect(staging / "earthgogreen.db")
        with target:
            source.backup(target)
        source.close()
        target.close()
        print(f"db: {(staging / 'earthgogreen.db').stat().st_size} bytes")
    else:
        print("db: tidak ada, dilewati")

    for folder in ("uploads", "avatars", "help"):
        source_dir = data_dir / folder
        if source_dir.exists():
            copied = 0
            for item in source_dir.rglob("*"):
                if not item.is_file():
                    continue
                relative = item.relative_to(source_dir)
                destination = staging / folder / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(item.read_bytes())
                copied += 1
            print(f"{folder}: {copied} file")

    if env_file.exists():
        (staging / "server.env").write_bytes(env_file.read_bytes())

    with tarfile.open(archive, "w:gz") as tar:
        for path in sorted(staging.rglob("*")):
            tar.add(path, arcname=str(path.relative_to(staging)))

print(f"archive: {archive} ({archive.stat().st_size} bytes)")
PY

chmod 600 "$ARCHIVE"
( cd "$BACKUP_DIR" && sha256sum "$(basename "$ARCHIVE")" >"$(basename "$ARCHIVE").sha256" )

# Simpan 14 hari terakhir.
find "$BACKUP_DIR" -maxdepth 1 -name 'earthgogreen-*.tar.gz' -mtime "+$KEEP_DAYS" -delete
find "$BACKUP_DIR" -maxdepth 1 -name 'earthgogreen-*.tar.gz.sha256' -mtime "+$KEEP_DAYS" -delete

echo "backup selesai: $ARCHIVE"
