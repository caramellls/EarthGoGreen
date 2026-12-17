#!/usr/bin/env bash
PORT="${PORT:-8000}"
echo "API   : $(pgrep -f 'uvicorn app.main:app' >/dev/null && echo running || echo stopped)"
echo "Port  : $PORT (bind 0.0.0.0)"
PORT="$PORT" python3 - <<'PY'
import os, urllib.request
port = os.environ["PORT"]
try:
    with urllib.request.urlopen(f"http://127.0.0.1:{port}/api/v1/healthz", timeout=5) as r:
        print("Health:", r.status, r.read().decode())
except Exception as exc:
    print("Health: unreachable", exc)
PY
if pgrep -f "cloudflared tunnel" >/dev/null; then
  echo "Tunnel: running"
else
  echo "Tunnel: stopped"
fi
if [ -f /opt/earthgogreen/public-url.txt ]; then
  echo "URL   : $(cat /opt/earthgogreen/public-url.txt)"
fi
last=$(find /data/backups -maxdepth 1 -name 'earthgogreen-*.tar.gz' -printf '%TY-%Tm-%Td %TH:%TM %p\n' 2>/dev/null | sort | tail -1)
echo "Backup: ${last:-belum ada}"
echo "Disk  : $(df -h /data | awk 'NR==2 {print $3 " / " $2 " (" $5 ")"}')"
