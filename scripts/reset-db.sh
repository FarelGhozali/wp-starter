#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f database/init.sql ]; then
  echo "Error: database/init.sql not found." >&2
  exit 1
fi

if docker compose version >/dev/null 2>&1; then
  COMPOSE_CMD=(docker compose)
elif command -v podman-compose >/dev/null 2>&1; then
  COMPOSE_CMD=(podman-compose)
elif podman compose version >/dev/null 2>&1; then
  COMPOSE_CMD=(podman compose)
else
  echo "Error: Neither 'docker compose' nor 'podman compose' is available." >&2
  exit 1
fi

echo "Stopping containers and resetting db_data/ from database/init.sql..."
"${COMPOSE_CMD[@]}" down

if [ -d db_data ]; then
  if command -v podman >/dev/null 2>&1 && podman unshare true >/dev/null 2>&1; then
    podman unshare rm -rf db_data 2>/dev/null || rm -rf db_data
  else
    rm -rf db_data
  fi
fi

"${COMPOSE_CMD[@]}" up -d

echo "Done! Local database has been re-seeded from database/init.sql."
