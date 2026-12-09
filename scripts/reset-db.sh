#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f database/init.sql ]; then
  echo "Error: database/init.sql not found." >&2
  exit 1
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

echo "Stopping containers and resetting db_data/ from database/init.sql..."
"${COMPOSE_CMD[@]}" down

if [ -d db_data ]; then
  if [ "${COMPOSE_CMD[0]}" = "podman" ] || [ "${COMPOSE_CMD[0]}" = "podman-compose" ]; then
    podman unshare rm -rf db_data 2>/dev/null || rm -rf db_data
  else
    rm -rf db_data 2>/dev/null || {
      "${COMPOSE_CMD[@]}" run --rm --no-deps --entrypoint sh mariadb -c "rm -rf /var/lib/mysql/* /var/lib/mysql/.[!.]*"
      rmdir db_data 2>/dev/null || true
    }
  fi
fi

"${COMPOSE_CMD[@]}" up -d

echo "Done! Local database has been re-seeded from database/init.sql."
