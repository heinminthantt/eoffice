#!/bin/bash
# Backup Postgres + private docs. Run via cron on prod. Copies stay on disk;
# sync one copy off-server (USB/rclone) — see PROD-DEPLOY.md.
set -euo pipefail
DIR="${BACKUP_DIR:-/backup}"
mkdir -p "$DIR"
DATE=$(date +%F-%H%M)
docker compose -f compose.yaml -f compose.prod.yaml --env-file .env.prod exec -T postgres \
  pg_dump -U "${DB_USERNAME:-sdr}" "${DB_DATABASE:-sdr}" | gzip > "$DIR/pg-$DATE.sql.gz"
VOL=$(docker volume inspect --format '{{.Mountpoint}}' "${COMPOSE_PROJECT_NAME:-backend}_app-storage" 2>/dev/null \
  || docker volume inspect --format '{{.Mountpoint}}' backend_app-storage)
tar -czf "$DIR/docs-$DATE.tar.gz" -C "$VOL" .
ls -t "$DIR"/pg-*.sql.gz | tail -n +8 | xargs -r rm --
ls -t "$DIR"/docs-*.tar.gz | tail -n +8 | xargs -r rm --
ls -lh "$DIR"
