# Architecture: wp-starter (Code-First Containerized WordPress)

## Repository Layout
- `wp_data/wp-content/themes/custom-theme/`: Primary modular theme (`functions.php`, `theme.json`, `inc/`, `template-parts/`, `assets/`).
- `wp_data/wp-content/plugins/custom-core/`: Dedicated plugin for domain logic, shortcodes, and custom REST API routes.
- `database/init.sql`: Text-based SQL snapshot imported automatically by MariaDB on first boot when `db_data/` is empty.
- `scripts/init-wp.sh`: One-command bootstrap for a fresh site (`up -d` -> wait for `wp-config.php` -> `wp core install` -> activate theme/plugin -> export `database/init.sql`).
- `scripts/sync-db.sh`: Exports active MariaDB database to `database/init.sql` before `git push`.
- `scripts/reset-db.sh`: Tears down containers, wipes `db_data/` (including rootless Podman subuid files), and re-hydrates from `database/init.sql` after `git pull`.

## Development Rules
1. Keep presentation code inside `wp_data/wp-content/themes/custom-theme/` and business logic / REST endpoints inside `wp_data/wp-content/plugins/custom-core/`.
2. Never edit WordPress core files (`wp_data/wp-admin/`, `wp_data/wp-includes/`).
3. Use `docker compose run --rm wpcli wp <command>` (or `podman compose`) for pages, menus, options, and plugin management instead of manual GUI clicks.
