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

WP_PORT="${WP_PORT:-8080}"
WP_URL="${WP_URL:-http://localhost:${WP_PORT}}"
WP_TITLE="${WP_TITLE:-Custom WordPress}"
WP_ADMIN_USER="${WP_ADMIN_USER:-admin}"
WP_ADMIN_PASSWORD="${WP_ADMIN_PASSWORD:-admin123}"
WP_ADMIN_EMAIL="${WP_ADMIN_EMAIL:-admin@example.com}"

if [ ! -d db_data ] || [ -z "$(ls -A db_data 2>/dev/null)" ]; then
  if "${COMPOSE_CMD[@]}" ps -q 2>/dev/null | grep -q .; then
    echo "Detected stale containers with missing db_data/; recreating stack..."
    "${COMPOSE_CMD[@]}" down
  fi
fi

echo "Starting containers with ${COMPOSE_CMD[*]}..."
"${COMPOSE_CMD[@]}" up -d

echo "Waiting for WordPress core files to initialize in wp_data/..."
for ((attempt = 1; attempt <= 60; attempt++)); do
  if [ -f wp_data/wp-config.php ] && [ -f wp_data/wp-settings.php ]; then
    break
  fi
  sleep 1
done

if [ ! -f wp_data/wp-config.php ]; then
  echo "Error: Timed out waiting for wp_data/wp-config.php." >&2
  exit 1
fi

mkdir -p wp_data/wp-content/uploads
"${COMPOSE_CMD[@]}" run --rm --user root --entrypoint sh wpcli -c "chown -R 33:33 /var/www/html/wp-content/uploads" >/dev/null 2>&1 || true

if "${COMPOSE_CMD[@]}" run --rm wpcli wp core is-installed >/dev/null 2>&1; then
  echo "WordPress is already installed."
else
  echo "Installing WordPress core at ${WP_URL}..."
  "${COMPOSE_CMD[@]}" run --rm wpcli wp core install \
    --url="${WP_URL}" \
    --title="${WP_TITLE}" \
    --admin_user="${WP_ADMIN_USER}" \
    --admin_password="${WP_ADMIN_PASSWORD}" \
    --admin_email="${WP_ADMIN_EMAIL}" \
    --skip-email
fi

echo "Activating custom-theme, custom-core, and pretty permalinks..."
"${COMPOSE_CMD[@]}" run --rm wpcli wp theme activate custom-theme
"${COMPOSE_CMD[@]}" run --rm wpcli wp plugin activate custom-core
"${COMPOSE_CMD[@]}" run --rm wpcli wp rewrite structure '/%postname%/' --hard

echo "Exporting initial database snapshot..."
./scripts/sync-db.sh

echo ""
echo "Bootstrap complete!"
echo "  Frontend : ${WP_URL}"
echo "  WP Admin : ${WP_URL}/wp-admin"
echo "  Username : ${WP_ADMIN_USER}"
echo "  Password : ${WP_ADMIN_PASSWORD}"
