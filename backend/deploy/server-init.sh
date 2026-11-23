#!/bin/bash
# Server init: WireGuard + firewall + auto-updates. Run once as root on prod server.
# Only 51820/udp is public. 443+22 reachable only via wg0.
set -euo pipefail
apt update && apt install -y wireguard ufw unattended-upgrades qrencode
systemctl enable --now unattended-upgrades

umask 077
[ -f /etc/wireguard/server.key ] || wg genkey | tee /etc/wireguard/server.key | wg pubkey > /etc/wireguard/server.pub
chmod 600 /etc/wireguard/server.key /etc/wireguard/wg0.conf 2>/dev/null || true

if [ ! -f /etc/wireguard/wg0.conf ]; then
cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
PrivateKey = $(cat /etc/wireguard/server.key)
Address = 10.50.0.1/24
ListenPort = 51820
PostUp = ufw route allow in on wg0 out on eth0
PostDown = ufw route delete allow in on wg0 out on eth0
EOF
chmod 600 /etc/wireguard/wg0.conf
fi

systemctl enable --now wg-quick@wg0

ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 51820/udp comment 'WireGuard only public port'
ufw allow in on wg0 to any port 443 comment 'HTTPS via VPN'
ufw allow in on wg0 to any port 22 comment 'SSH via VPN'
ufw --force enable
ufw status verbose
echo "Server pubkey: $(cat /etc/wireguard/server.pub)"
echo "Router: forward ONLY 51820/UDP. Never 22/80/443/5432/6379/8000."
