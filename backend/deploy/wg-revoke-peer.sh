#!/bin/bash
# Emergency host-side revoke: ./wg-revoke-peer.sh 10.50.0.4  (run on server as root)
#
# NOTE: the app database is the source of truth for peers. The host sync
# (wg-sync-host.sh, cron --check) rewrites wg0.conf from the DB within a
# minute and will RESURRECT a peer removed only here. The normal path is to
# revoke the device in the app; use this script only to cut access instantly
# on the host, then revoke in the app as well.
set -euo pipefail
IP="${1:?usage: wg-revoke-peer.sh 10.50.0.4}"
CONF=/etc/wireguard/wg0.conf
cp "$CONF" "$CONF.bak.$(date +%F-%H%M)"
# Remove exactly the [Peer] block whose AllowedIPs is $IP/32.
# The parser splits the file into the preamble ([Interface] etc.) and peer
# blocks, where a block owns the blank/comment lines immediately before its
# [Peer] header (the shape `php artisan wg:export` emits:
#   <blank> [Peer] / # name ip / PublicKey / AllowedIPs [/ PresharedKey]).
# It replaces the old fixed ~5-line lookahead, which did not match that
# shape and could no-op or eat neighbouring lines.
python3 - "$CONF" "$IP" <<'PY'
import sys
path, ip = sys.argv[1], sys.argv[2]
lines = open(path).read().splitlines(keepends=True)

preamble, blocks, pending, cur = [], [], [], None
for ln in lines:
    if ln.strip() == '[Peer]':
        cur = (pending, [ln])
        pending = []
        blocks.append(cur)
    elif cur is None:
        preamble.append(ln)
    elif ln.strip() == '' or ln.lstrip().startswith('#'):
        # Separator / comment: tentatively the NEXT block's lead-in. If no
        # next block comes, it is re-attached to the current block below.
        pending.append(ln)
    else:
        if pending:
            cur[1].extend(pending)
            pending = []
        cur[1].append(ln)
if pending and blocks:
    blocks[-1][1].extend(pending)

def is_target(block):
    _lead, body = block
    return any(l.startswith('AllowedIPs') and ip in l for l in body)

kept = [b for b in blocks if not is_target(b)]
if len(kept) == len(blocks):
    sys.exit(f"no peer block with AllowedIPs {ip}/32 found in {path}")

out = list(preamble)
for lead, body in kept:
    out.extend(lead)
    out.extend(body)
open(path, 'w').writelines(out)
print(f"removed 1 peer block for {ip}")
PY
wg syncconf wg0 <(wg-quick strip "$CONF")
wg show
echo "Revoked $IP on this host. Also revoke the device in the app: the host sync applies DB state within a minute and would otherwise restore it."
