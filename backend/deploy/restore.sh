#!/bin/bash
# Restore test: ./restore.sh /backup/pg-DATE.sql.gz /backup/docs-DATE.tar.gz
# Run on a scratch host first — untested backup = no backup.
set -euo pipefail
PG="${1:?pg dump}"; DOCS="${2:?docs tar}"
docker compose -f compose.yaml -f compose.prod.yaml --env-file .env.prod up -d postgres
sleep 5
gunzip -c "$PG" | docker compose -f compose.yaml -f compose.prod.yaml --env-file .env.prod exec -T postgres \
  psql -U "${DB_USERNAME:-sdr}" "${DB_DATABASE:-sdr}"
VOL=$(docker volume inspect --format '{{.Mountpoint}}' backend_app-storage)
tar -xzf "$DOCS" -C "$VOL"
docker compose -f compose.yaml -f compose.prod.yaml --env-file .env.prod up -d
echo "Restored. Login via VPN and verify a document opens."
