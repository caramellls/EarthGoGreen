#!/usr/bin/env bash
# Watchdog EarthGoGreen API + Cloudflare quick tunnel.
# Container ini PID 1-nya bukan init (tanpa systemd), jadi pakai nohup + loop.
# PORT dipakai bila Railway meng-inject-nya; default 8000.

set -u
ROOT=/opt/earthgogreen
API_LOG=/var/log/earthgogreen.log
TUN_LOG=/var/log/cloudflared.out
URL_FILE=$ROOT/public-url.txt
PORT="${PORT:-8000}"

mkdir -p /data/uploads /data/avatars /data/help /var/log "$ROOT"

start_api() {
  cd "$ROOT/server" || exit 1
  nohup "$ROOT/venv/bin/uvicorn" app.main:app \
    --host 0.0.0.0 --port "$PORT" --proxy-headers \
    >>"$API_LOG" 2>&1 &
}

start_tunnel() {
  nohup cloudflared tunnel --url "http://127.0.0.1:$PORT" --no-autoupdate \
    >>"$TUN_LOG" 2>&1 &
}

watch_api() {
  while true; do
    if ! pgrep -f "uvicorn app.main:app" >/dev/null 2>&1; then
      start_api
    fi
    sleep 10
  done
}

watch_tunnel() {
  while true; do
    if ! pgrep -f "cloudflared tunnel" >/dev/null 2>&1; then
      start_tunnel
    fi
    sleep 12
    url=$(grep -oE 'https://[-a-z0-9]+\.trycloudflare\.com' "$TUN_LOG" 2>/dev/null | tail -1)
    if [ -n "$url" ]; then
      printf '%s\n' "$url" >"$URL_FILE"
    fi
  done
}

watch_backup() {
  while true; do
    "$ROOT/backup.sh" >>/var/log/backup.log 2>&1 || true
    sleep "${BACKUP_INTERVAL:-21600}"
  done
}

if [ "${1:-}" = "--once" ]; then
  # Start both once, lalu keluar (dipakai saat login SSH).
  if ! pgrep -f "uvicorn app.main:app" >/dev/null 2>&1; then
    start_api
  fi
  if ! pgrep -f "cloudflared tunnel" >/dev/null 2>&1; then
    start_tunnel
  fi
  "$ROOT/backup.sh" --if-stale >>/var/log/backup.log 2>&1 || true
  sleep 15
  grep -oE 'https://[-a-z0-9]+\.trycloudflare\.com' "$TUN_LOG" 2>/dev/null | tail -1 >"$URL_FILE"
  exit 0
fi

watch_api &
watch_tunnel &
watch_backup &
wait
