#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a
  # shellcheck source=/dev/null
  source .env
  set +a
fi

detect_compose() {
  if podman compose version >/dev/null 2>&1 && podman compose ps -q 2>/dev/null | grep -q .; then
    COMPOSE_CMD=(podman compose)
  elif docker compose version >/dev/null 2>&1 && docker info >/dev/null 2>&1 && docker compose ps -q 2>/dev/null | grep -q .; then
    COMPOSE_CMD=(docker compose)
  elif docker compose version >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    COMPOSE_CMD=(docker compose)
  elif podman compose version >/dev/null 2>&1; then
    COMPOSE_CMD=(podman compose)
  elif command -v podman-compose >/dev/null 2>&1; then
    COMPOSE_CMD=(podman-compose)
  else
    echo "Error: Neither a running Docker daemon ('docker compose') nor 'podman compose' is available." >&2
    exit 1
  fi
}

detect_compose

DB_NAME="${DB_NAME:-wordpress}"
DB_USER="${DB_USER:-wp_user}"
DB_PASSWORD="${DB_PASSWORD:-wp_password}"

mkdir -p database

echo "Exporting database '${DB_NAME}' to database/init.sql..."
"${COMPOSE_CMD[@]}" exec -T mariadb mariadb-dump \
  --single-transaction \
  --no-tablespaces \
  -u"${DB_USER}" \
  -p"${DB_PASSWORD}" \
  "${DB_NAME}" > database/init.sql

echo "Done! Snapshot saved to database/init.sql ($(du -h database/init.sql | cut -f1))."
echo "Ready for: git add . && git commit -m 'sync: update code and database snapshot' && git push"
