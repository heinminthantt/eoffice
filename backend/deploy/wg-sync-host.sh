#!/bin/bash
# Host-side sync: pulls active peers from Laravel DB and reloads wg0.
# Two modes:
#   sudo ./deploy/wg-sync-host.sh          instant sync (after issuing/revoking)
#   sudo ./deploy/wg-sync-host.sh --check  idempotent: syncs ONLY if peers changed
#                                          (for root cron — sysadmin never touches terminal)
# The container never touches the host interface directly.
set -euo pipefail
cd "$(dirname "$0")/.."
CHECK=0
[ "${1:-}" = "--check" ] && CHECK=1

PEERS=$(docker compose -f compose.yaml -f compose.prod.yaml --env-file .env.prod exec -T app php artisan wg:export)
HASH_FILE=/var/lib/wg-autosync.last
NEW_HASH=$(printf '%s' "$PEERS" | sha256sum | cut -d' ' -f1)
OLD_HASH=$(cat "$HASH_FILE" 2>/dev/null || echo "")

if [ "$CHECK" = "1" ] && [ "$NEW_HASH" = "$OLD_HASH" ]; then
  exit 0  # nothing changed — no backup spam, no reload
fi

CONF=/etc/wireguard/wg0.conf
cp "$CONF" "$CONF.bak.$(date +%F-%H%M)"
# Keep the [Interface] section (everything before the first [Peer]), replace peers.
python3 - "$CONF" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
iface = text.split('[Peer]')[0].rstrip() + "\n"
open(path, 'w').write(iface)
PY
printf '%s\n' "$PEERS" >> "$CONF"
chmod 600 "$CONF"
wg syncconf wg0 <(wg-quick strip "$CONF")
printf '%s' "$NEW_HASH" > "$HASH_FILE"
[ "$CHECK" = "1" ] || wg show
