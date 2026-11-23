#!/bin/bash
# Add one WireGuard device: ./wg-add-peer.sh "Maung Phone"  (run on server as root)
# Prints .conf + QR. Private key shown once — delete local copy after delivery.
set -euo pipefail
NAME="${1:?usage: wg-add-peer.sh \"Device Name\"}"
CONF=/etc/wireguard/wg0.conf
TMPD=$(mktemp -d)
trap "rm -rf $TMPD" EXIT
umask 077
wg genkey | tee "$TMPD/priv" | wg pubkey > "$TMPD/pub"
PRIV=$(cat "$TMPD/priv"); PUB=$(cat "$TMPD/pub")

# Next free 10.50.0.x (2..254)
USED=$(grep -oE '10\.50\.0\.[0-9]+' "$CONF" | grep -oE '[0-9]+$' | sort -n | uniq || true)
IP=""
for i in $(seq 2 254); do
  echo "$USED" | grep -qx "$i" || { IP="10.50.0.$i"; break; }
done
[ -n "$IP" ] || { echo "subnet full"; exit 1; }

cat >> "$CONF" <<EOF

[Peer]
# $NAME $IP
PublicKey = $PUB
AllowedIPs = $IP/32
EOF
chmod 600 "$CONF"
wg syncconf wg0 <(wg-quick strip "$CONF")

SERVER_PUB=$(cat /etc/wireguard/server.pub)
ENDPOINT="${WG_ENDPOINT:-YOUR_PUBLIC_IP:51820}"
OUT="$TMPD/$IP.conf"
cat > "$OUT" <<EOF
[Interface]
PrivateKey = $PRIV
Address = $IP/32
DNS = 10.50.0.1

[Peer]
PublicKey = $SERVER_PUB
Endpoint = $ENDPOINT
AllowedIPs = 10.50.0.0/24
PersistentKeepalive = 25
EOF
echo "--- $NAME -> $IP ---"
cat "$OUT"
echo "--- QR (scan in WireGuard app) ---"
qrencode -t ansiutf8 < "$OUT"
echo "Config also at: $OUT (copy then shred after delivery)"
cp "$OUT" "./${IP//./-}.conf"
