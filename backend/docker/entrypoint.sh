#!/bin/sh
set -e

# Real env vars win over .env file values in Laravel, so compose-provided
# DB/Redis settings apply without editing .env.
until pg_isready -h "${DB_HOST:-postgres}" -p "${DB_PORT:-5432}" -U "${DB_USERNAME:-sdr}"; do
  echo "Waiting for postgres..."
  sleep 1
done

# Only one service migrates (see MIGRATE_ON_BOOT in compose.yaml) —
# concurrent migrate+seed from app+worker corrupts fresh databases.
if [ "${MIGRATE_ON_BOOT:-true}" = "true" ]; then
  php artisan migrate --force

# Seed only into an empty database (seeders aren't idempotent).
# SEED_ON_BOOT=false explicitly disables seeding even when empty (prod).
# Outside local, seeding also requires the SEED_*_PASSWORD env vars —
# without them UserSeeder would abort mid-boot, so skip loudly instead of
# creating accounts with known passwords or crash-looping the container.
if [ "${SEED_ON_BOOT:-}" != "false" ]; then
if [ "${SEED_ON_BOOT:-}" = "true" ] || [ "$(php artisan tinker --execute='echo App\Models\User::count();' 2>/dev/null | tr -d '[:space:]')" = "0" ]; then
if [ "${APP_ENV:-production}" != "local" ] && { [ -z "${SEED_ADMIN_PASSWORD:-}" ] || [ -z "${SEED_SYSADMIN_PASSWORD:-}" ] || [ -z "${SEED_UPLOADER_PASSWORD:-}" ]; }; then
  echo "entrypoint: SEED_ADMIN_PASSWORD / SEED_SYSADMIN_PASSWORD / SEED_UPLOADER_PASSWORD not all set — SKIPPING db:seed (no seeded accounts created)."
else
  php artisan db:seed --force
fi
fi
fi
fi

php artisan storage:link || true
if [ "$(id -u)" = "0" ]; then
  chown -R www-data:www-data storage bootstrap/cache
fi

exec "$@"
