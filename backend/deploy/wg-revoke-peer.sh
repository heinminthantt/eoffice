#!/bin/bash
# Revoke one device: ./wg-revoke-peer.sh 10.50.0.4  (run on server as root)
# Then disable the app login in system_admin panel.
set -euo pipefail
IP="${1:?usage: wg-revoke-peer.sh 10.50.0.4}"
CONF=/etc/wireguard/wg0.conf
cp "$CONF" "$CONF.bak.$(date +%F-%H%M)"
# Remove the [Peer] block whose AllowedIPs matches $IP
python3 - "$CONF" "$IP" <<'PY'
import sys
path, ip = sys.argv[1], sys.argv[2]
lines = open(path).read().splitlines(keepends=True)
out, skip = [], False
for i, ln in enumerate(lines):
    if ln.strip() == '[Peer]':
        block = ''.join(lines[i:i+5])
        skip = ip in block
        if skip:
            continue
    if skip:
        if ln.strip().startswith('AllowedIPs') and ip in ln:
            skip = 'end-after-this'
            continue
        if skip == 'end-after-this' and ln.strip() == '':
            skip = False
            continue
        if skip == 'end-after-this':
            skip = False
        else:
            continue
    out.append(ln)
open(path, 'w').writelines(out)
PY
wg syncconf wg0 <(wg-quick strip "$CONF")
wg show
echo "Revoked $IP. Also toggle-active the user in the app."
