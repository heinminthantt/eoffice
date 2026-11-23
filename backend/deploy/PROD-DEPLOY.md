# Production deploy (physical server, VPN-only)

Dev stays on Fedora (`compose.yaml` + `.env.docker`). Prod uses overlay files — never copy `.env.docker` to prod.

## 1. On prod server (Ubuntu 24.04)

```bash
git clone <repo> eoffice && cd eoffice/backend
cp .env.prod.example .env.prod
# fill: APP_KEY (php artisan key:generate --show), DB_PASSWORD, REDIS_PASSWORD (32+ chars)
sudo ./deploy/server-init.sh
# note Server pubkey output -> put into .env.prod WG_SERVER_PUBKEY
docker compose -f compose.yaml -f compose.prod.yaml --env-file .env.prod up -d --build
```

Router: forward **only 51820/UDP** to server. Never 22/80/443/5432/6379/8000.
SSH: `ListenAddress 10.50.0.1`, `PasswordAuthentication no`.

## 2. Clients (Windows + Android, no browser)

Each device gets its own key (never shared):
```bash
sudo ./deploy/wg-add-peer.sh "Maung Phone"   # prints .conf + QR
```
- Windows: WireGuard app → Import `.conf` file. Add `10.50.0.1 docs.internal` to `C:\Windows\System32\drivers\etc\hosts`.
- Android: WireGuard app → Scan QR.
- App build (on Fedora):
```bash
flutter build windows --release --dart-define=ENV=prod --dart-define=API_URL=https://docs.internal
flutter build apk --release --dart-define=ENV=prod --dart-define=API_URL=https://docs.internal
```
Trust Caddy internal CA once per device (shown in app VPN screen after first connect fails, or `docker compose exec caddy caddy trust` export).

Revoke lost device: `sudo ./deploy/wg-revoke-peer.sh 10.50.0.4` + toggle-active user in app.

## 2b. Hands-free sync (recommended — sysadmin never uses terminal)

One-time setup on the server (root cron checks every minute, syncs only on change):
```bash
sudo crontab -e
# add:
* * * * * /root/eoffice/backend/deploy/wg-sync-host.sh --check >> /var/log/wg-autosync.log 2>&1
```
After that the full flow is app-only: system_admin → users → 🔑 → Issue → hand config to user. Within ~60s the peer is live; revoke works the same way. Keep `wg-sync-host.sh` (no flag) for instant sync when you don't want to wait.

## 3. Backups

Cron daily `./deploy/backup.sh`, copy `/backup/*` off-server (USB/rclone). Test quarterly with `./deploy/restore.sh` on scratch host.

## 4. Security test (before go-live)

Without VPN: `nmap` shows only 51820/udp; `curl https://server` times out; 5432/6379/8000/22 refuse.
With VPN: login works; uploader `GET /admin/*` 403; `/documents/AAA` → change to `BBB` 403; bad `.exe→.pdf` rejected; `APP_DEBUG=false` (no trace); revoked peer `wg show` gone.
