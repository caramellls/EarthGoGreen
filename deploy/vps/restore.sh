#!/usr/bin/env bash
# Restore backup EarthGoGreen. HANYA dijalankan manual saat benar-benar perlu.
#
#   restore.sh /data/backups/earthgogreen-YYYYmmdd-HHMMSS.tar.gz [--with-media]
#
# Tanpa --with-media: hanya database. Dengan --with-media: upload + avatar ikut
# ditimpa. File lama disimpan sebagai *.sebelum-restore supaya bisa dibatalkan.
set -euo pipefail

ROOT=/opt/earthgogreen
DATA_DIR=/data
ARCHIVE="${1:?pakai: restore.sh <archive.tar.gz> [--with-media]}"
WITH_MEDIA="${2:-}"

[ -f "$ARCHIVE" ] || { echo "archive tidak ada: $ARCHIVE"; exit 1; }
if [ -f "$ARCHIVE.sha256" ]; then
  ( cd "$(dirname "$ARCHIVE")" && sha256sum -c "$(basename "$ARCHIVE").sha256" )
fi

work=$(mktemp -d)
tar -xzf "$ARCHIVE" -C "$work"
[ -f "$work/earthgogreen.db" ] || { echo "database tidak ada di archive"; exit 1; }

pkill -f "watchdog.sh" 2>/dev/null || true
pkill -f "uvicorn app.main:app" 2>/dev/null || true
sleep 2

stamp=$(date -u +%Y%m%d-%H%M%S)
if [ -f "$DATA_DIR/earthgogreen.db" ]; then
  mv "$DATA_DIR/earthgogreen.db" "$DATA_DIR/earthgogreen.db.sebelum-restore-$stamp"
fi
cp "$work/earthgogreen.db" "$DATA_DIR/earthgogreen.db"
chmod 600 "$DATA_DIR/earthgogreen.db"

if [ "$WITH_MEDIA" = "--with-media" ]; then
  for folder in uploads avatars help; do
    if [ -d "$work/$folder" ]; then
      mkdir -p "$DATA_DIR/$folder"
      cp -a "$work/$folder/." "$DATA_DIR/$folder/"
    fi
  done
fi

if [ -f "$work/server.env" ]; then
  cp "$work/server.env" "$ROOT/server/.env"
  chmod 600 "$ROOT/server/.env"
  echo ".env dari backup dipulihkan"
fi

rm -rf "$work"
nohup "$ROOT/watchdog.sh" >/var/log/watchdog.log 2>&1 &
sleep 8
"$ROOT/status.sh"
echo "restore selesai. File database lama: $DATA_DIR/earthgogreen.db.sebelum-restore-$stamp"
