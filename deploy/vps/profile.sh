# Dipasang di /etc/profile.d/earthgogreen.sh
# Saat login SSH, pastikan API + tunnel hidup kalau sempat mati.
if [ -z "${EARTHGOGREEN_BOOTED:-}" ]; then
  export EARTHGOGREEN_BOOTED=1
  /opt/earthgogreen/watchdog.sh --once >/dev/null 2>&1 || true
fi
