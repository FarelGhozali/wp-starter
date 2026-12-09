# `wp-starter` — Code-First, Reproducible WordPress Engineering Stack

A containerized, zero-bloat WordPress starter repository (**Caddy + PHP-FPM + MariaDB + WP-CLI**) engineered for **code-first theme and plugin development**, **deterministic multi-device Git synchronization**, **headless WP-CLI automation**, and **AI-assisted development via Serena MCP**.

---

## Table of Contents

1. [Architectural Philosophy & First Principles](#1-architectural-philosophy--first-principles)
2. [System Architecture & Request/Data Flows](#2-system-architecture--requestdata-flows)
3. [Repository Structure & Git Tracking Rules](#3-repository-structure--git-tracking-rules)
4. [Container Stack Internals (`compose.yaml` & `uploads.ini`)](#4-container-stack-internals-composeyaml--uploadsini)
5. [Environment Variables & Multi-Project Isolation](#5-environment-variables--multi-project-isolation)
6. [Automation Scripts Deep-Dive (`scripts/*.sh`)](#6-automation-scripts-deep-dive-scriptssh)
7. [End-to-End Lifecycle Playbooks](#7-end-to-end-lifecycle-playbooks)
8. [Theme & Plugin Engineering Reference](#8-theme--plugin-engineering-reference)
9. [WP-CLI Operations Cookbook](#9-wp-cli-operations-cookbook)
10. [AI-Assisted Development with Serena MCP](#10-ai-assisted-development-with-serena-mcp)
11. [Production Deployment & Security Hardening](#11-production-deployment--security-hardening)
12. [Troubleshooting Matrix](#12-troubleshooting-matrix)

---

## 1. Architectural Philosophy & First Principles

In modern application frameworks like **Laravel** or **Next.js**, application state is either strictly code-defined (routes, schemas, migrations, seeders) or cleanly separated from runtime dependencies (`vendor/`, `node_modules/`). Standard WordPress setups break this model in two ways:

1. **The Dual-State Problem (Stateless Code vs. Stateful Database):**
   - Active theme selection (`template` / `stylesheet`), active plugins (`active_plugins`), site URLs (`siteurl` / `home`), published pages, navigation menus, and widget/plugin settings are stored inside **MariaDB tables** (`wp_options`, `wp_posts`, `wp_postmeta`, `wp_terms`), not in source files.
   - Committing PHP/CSS/JS files alone leaves the database empty on another machine, forcing a manual `wp-admin/install.php` setup wizard on every fresh clone.
   - Conversely, committing live InnoDB files (`db_data/`) directly to Git causes binary bloat and database corruption if snapshotted while `mariadbd` is running.
2. **Core & Page-Builder Bloat:**
   - Committing WordPress core (`wp-admin/`, `wp-includes/`) pollutes Git diffs and slows down language servers.
   - Visual page builders serialize layout trees into `wp_postmeta`, degrading performance and making code review or AST-based AI refactoring impractical.

### How `wp-starter` Solves Both

| Layer | Analogous Concept (Laravel / Next.js) | Implementation in `wp-starter` | Version Controlled? |
| :--- | :--- | :--- | :--- |
| **Runtime Engine** | `vendor/` or `node_modules/` | `wp_data/wp-admin/`, `wp_data/wp-includes/`, `wp_data/*.php` (auto-populated by `wordpress:fpm` container on first boot) | **No** (`.gitignore`) |
| **Presentation & Logic** | `resources/views/` & `app/` | `wp_data/wp-content/themes/custom-theme/` & `wp_data/wp-content/plugins/custom-core/` | **Yes** |
| **Uploaded Media** | `storage/app/public/` | `wp_data/wp-content/uploads/` | **Yes** |
| **Live Database Binary** | Local Postgres/MySQL volume | `db_data/` (`/var/lib/mysql` inside MariaDB container) | **No** (`.gitignore`) |
| **Deterministic DB State** | `database/seeders/` | `database/init.sql` (exported via `mariadb-dump --single-transaction` and auto-imported on fresh boot) | **Yes** |

---

## 2. System Architecture & Request/Data Flows

```mermaid
flowchart TD
    subgraph Host["Host Filesystem (Git Working Tree)"]
        TRACKED["Git-Tracked Source & State<br/>• compose.yaml, uploads.ini, .env.example<br/>• scripts/ (init-wp.sh, sync-db.sh, reset-db.sh)<br/>• database/init.sql (Deterministic SQL dump)<br/>• wp_data/wp-content/themes/custom-theme/<br/>• wp_data/wp-content/plugins/custom-core/<br/>• wp_data/wp-content/uploads/"]
        IGNORED["Git-Ignored Runtime Directories<br/>• wp_data/ (WordPress core files)<br/>• db_data/ (Live MariaDB InnoDB data)<br/>• caddy_data/, caddy_config/, .env"]
        SERENA["Serena MCP Server (Optional)<br/>PHP Intelephense LSP on 127.0.0.1:8001"]
    end

    subgraph Stack["Container Compose Network"]
        CADDY["caddy (caddy:alpine)<br/>HTTP Reverse Proxy & Static Server<br/>Host :8080 -> Container :80"]
        FPM["wordpress (wordpress:fpm)<br/>PHP-FPM Runtime + uploads.ini<br/>FastCGI :9000"]
        MARIADB["mariadb (mariadb:lts)<br/>TCP :3306 + healthcheck.sh<br/>Auto-imports /docker-entrypoint-initdb.d/*.sql"]
        WPCLI["wpcli (wordpress:cli)<br/>Profile: tools | UID 33:33 (www-data)"]
    end

    Client["Browser / API Client"] -->|"HTTP :8080"| CADDY
    CADDY -->|"Static assets (/wp-content/*)"| TRACKED
    CADDY -->|"PHP requests (*.php)"| FPM
    FPM -->|"TCP :3306"| MARIADB
    MARIADB <-->|"Bind mount /var/lib/mysql"| IGNORED
    TRACKED -->|"Read-only seed on empty db_data/"| MARIADB
    WPCLI -.->|"wp core / post / menu / option"| MARIADB
    WPCLI -.->|"Writes files as UID 33:33"| TRACKED
    SERENA <-->|"AST / Symbol edits"| TRACKED
```

### Boot & Hydration Sequence

1. **First Boot on a New Machine (`db_data/` does not exist):**
   - `mariadb` initializes `/var/lib/mysql` and automatically executes `database/init.sql` mounted at `/docker-entrypoint-initdb.d/init.sql`.
   - `wordpress` (`php-fpm`) inspects `/var/www/html` (`wp_data/`). Because `wp-includes/version.php` is missing, the container copies WordPress core into `wp_data/` and generates `wp-config.php` **without overwriting** your existing `wp_data/wp-content/` directories.
   - `caddy` routes incoming requests on `http://localhost:${WP_PORT:-8080}` to PHP-FPM (`wordpress:9000`) and serves static files directly.
2. **Subsequent Boots (`db_data/` already exists):**
   - `mariadb` skips `/docker-entrypoint-initdb.d/` and mounts existing `db_data/` immediately (~2–5 seconds startup).
   - `wordpress` detects existing core files in `wp_data/` and starts PHP-FPM immediately.

---

## 3. Repository Structure & Git Tracking Rules

```text
wp-starter/
├── compose.yaml                     # Container definitions: mariadb, wordpress, caddy, wpcli
├── .env.example                     # Template for local port & database overrides
├── .gitignore                       # Precise allowlist/blocklist for WordPress + Docker/Podman
├── .gitattributes                   # Enforces LF line endings across Linux, macOS, and Windows
├── uploads.ini                      # Custom PHP limits (512M RAM, 128M upload, 300s timeout)
├── database/
│   ├── .gitkeep                     # Preserves empty directory before initial bootstrap
│   └── init.sql                     # Generated SQL snapshot (created by init-wp.sh / sync-db.sh)
├── scripts/
│   ├── init-wp.sh                   # One-command installation & initial snapshot generator
│   ├── sync-db.sh                   # Exports active MariaDB database to database/init.sql
│   └── reset-db.sh                  # Wipes local db_data/ and re-imports database/init.sql
├── .serena/
│   ├── .gitignore                   # Ignores local LSP cache & machine-specific project.local.yml
│   ├── project.yml                  # Scopes PHP LSP strictly to custom-theme & custom-core
│   └── memories/
│       └── architecture.md          # Architectural rules loaded automatically by Serena MCP
└── wp_data/
    └── wp-content/
        ├── themes/
        │   └── custom-theme/        # Modular, strict-typed starter theme
        │       ├── style.css        # Theme header metadata
        │       ├── theme.json       # WordPress schema v3 design tokens
        │       ├── functions.php    # Module loader (inc/*.php)
        │       ├── inc/
        │       │   ├── setup.php    # Theme supports & navigation menu locations
        │       │   ├── assets.php   # Cache-busted CSS/JS enqueueing via filemtime()
        │       │   └── cpt.php      # Custom Post Type & taxonomy registrations
        │       ├── template-parts/
        │       │   └── hero.php     # Parameterized hero component ($args)
        │       ├── front-page.php   # Front page template
        │       ├── index.php        # Fallback archive/post loop template
        │       ├── single.php       # Single post template
        │       ├── page.php         # Static page template
        │       ├── 404.php          # Not-found template
        │       └── assets/
        │           ├── css/main.css # Design system tokens & responsive layout styles
        │           └── js/main.js   # Frontend JavaScript entry point
        ├── plugins/
        │   └── custom-core/         # Decoupled business logic & REST API plugin
        │       └── custom-core.php  # Registers GET /wp-json/custom/v1/health
        └── uploads/                 # Media library files (tracked in Git)
```

### `.gitignore` Tracking Matrix

`.gitignore` uses negative negation patterns (`!`) so WordPress core files are ignored while your custom code, third-party plugins/themes, and media uploads remain tracked:

| Path Pattern | Git Status | Reason |
| :--- | :--- | :--- |
| `.env` | Ignored | Machine-specific port or credential overrides. |
| `db_data/`, `caddy_data/`, `caddy_config/` | Ignored | Live binary database tablespaces and Caddy TLS/runtime state. |
| `.serena/cache/`, `.serena/project.local.yml` | Ignored | Machine-specific LSP symbol caches and local overrides. |
| `wp_data/*` (except `wp_data/wp-content/`) | Ignored | WordPress core (`wp-admin/`, `wp-includes/`, `wp-config.php`, etc.) regenerated automatically by the container. |
| `wp_data/wp-content/themes/*` (except `twenty*/` & `index.php`) | **Tracked** | Tracks `custom-theme/` and any additional custom or commercial themes you add. |
| `wp_data/wp-content/plugins/*` (except `akismet/`, `hello.php`, `index.php`) | **Tracked** | Tracks `custom-core/` and any plugins installed via WP-CLI or WP Admin. |
| `wp_data/wp-content/uploads/` | **Tracked** | Preserves uploaded images, PDFs, and media attachments across clones. |
| `database/init.sql` | **Tracked** | Carries pages, menus, theme activation, options, and plugin settings across machines. |

---

## 4. Container Stack Internals (`compose.yaml` & `uploads.ini`)

### Services Breakdown

| Service | Image | Network / Ports | User / Permissions | Key Configuration Details |
| :--- | :--- | :--- | :--- | :--- |
| **`mariadb`** | `mariadb:lts` | Internal `:3306` | `mysql` (`999:999`) | Mounts `./db_data:/var/lib/mysql:Z` and `./database:/docker-entrypoint-initdb.d:Z`. Sets `MARIADB_AUTO_UPGRADE: "1"` so `.my-healthcheck.cnf` is maintained automatically. Healthcheck runs `healthcheck.sh --connect --innodb_initialized` every `5s` (`start_period: 15s`). |
| **`wordpress`** | `wordpress:fpm` | Internal `:9000` | `www-data` (`33:33`) | Waits for `mariadb` (`condition: service_healthy`). Mounts `./wp_data:/var/www/html:z` and `./uploads.ini:/usr/local/etc/php/conf.d/uploads.ini:z`. Injects `WP_HOME`, `WP_SITEURL`, and `WP_DEBUG` constants via `WORDPRESS_CONFIG_EXTRA`. |
| **`caddy`** | `caddy:alpine` | Host `${WP_PORT:-8080}:80` | `root` | Serves static assets directly from `/var/www/html` (`./wp_data:z`), enables `gzip` compression, and proxies PHP requests via `php_fastcgi wordpress:9000`. |
| **`wpcli`** | `wordpress:cli` | Internal network | `33:33` (`www-data`) | Assigned to `profiles: ["tools"]` so it never runs as a background daemon. Shares `./wp_data:/var/www/html:z` with matching UID `33:33` so files created by WP-CLI have identical ownership to PHP-FPM. |

### SELinux Volume Relabeling (`:Z` vs `:z`)

On SELinux-enforcing Linux distributions (such as Fedora, RHEL, or AlmaLinux), bind mounts require explicit relabeling flags:
- **`:Z` (Private unshared label)** is used on `./db_data` and `./database` because only the `mariadb` container accesses those directories.
- **`:z` (Shared container label)** is used on `./wp_data` and `./uploads.ini` because multiple containers (`wordpress`, `caddy`, and `wpcli`) read and write `/var/www/html` concurrently. Using `:Z` on `./wp_data` would lock `caddy` out with `403 Forbidden` errors.

### PHP Runtime Limits (`uploads.ini`)

Mounted directly into PHP-FPM (`/usr/local/etc/php/conf.d/uploads.ini`):

```ini
file_uploads = On
memory_limit = 512M
upload_max_filesize = 128M
post_max_size = 128M
max_execution_time = 300
```

*(Note: WP-CLI uses its own CLI PHP configuration, while web uploads and `wp-admin` actions use `uploads.ini` inside the `wordpress` container.)*

---

## 5. Environment Variables & Multi-Project Isolation

`compose.yaml` and `scripts/*.sh` provide built-in fallback defaults for every variable. Creating a `.env` file is **completely optional** unless you want to customize credentials or run multiple WordPress projects at the same time.

| Variable | Default Value | Used By | Purpose |
| :--- | :--- | :--- | :--- |
| `WP_PORT` | `8080` | `compose.yaml`, `init-wp.sh` | Host port bound to Caddy (`80`) and injected into `WP_HOME` / `WP_SITEURL`. |
| `WP_URL` | `http://localhost:${WP_PORT}` | `init-wp.sh` | Base URL passed to `wp core install`. |
| `WP_TITLE` | `Custom WordPress` | `init-wp.sh` | Initial WordPress site title during installation. |
| `WP_ADMIN_USER` | `admin` | `init-wp.sh` | Initial WordPress administrator username. |
| `WP_ADMIN_PASSWORD` | `admin123` | `init-wp.sh` | Initial WordPress administrator password. |
| `WP_ADMIN_EMAIL` | `admin@example.com` | `init-wp.sh` | Initial WordPress administrator email. |
| `DB_ROOT_PASSWORD` | `rootpassword` | `compose.yaml` | MariaDB `root` password. |
| `DB_NAME` | `wordpress` | `compose.yaml`, `sync-db.sh` | MariaDB database name. |
| `DB_USER` | `wp_user` | `compose.yaml`, `sync-db.sh` | MariaDB application username. |
| `DB_PASSWORD` | `wp_password` | `compose.yaml`, `sync-db.sh` | MariaDB application password. |

### Running Multiple WordPress Projects Concurrently

Because `compose.yaml` intentionally omits static `container_name` fields, Docker and Podman namespace networks and containers automatically using the project folder name (e.g., `project-alpha-caddy-1`, `project-beta-caddy-1`).

To run a second project alongside an existing one on port `8080`:

```bash
cp .env.example .env
sed -i 's/WP_PORT=8080/WP_PORT=8081/' .env
./scripts/init-wp.sh
```

If you change `WP_PORT` on a project that **already has a seeded database**, update the stored URLs in MariaDB once:

```bash
docker compose run --rm wpcli wp search-replace 'http://localhost:8080' 'http://localhost:8081' --all-tables
```

---

## 6. Automation Scripts Deep-Dive (`scripts/*.sh`)

All three scripts in `scripts/` share a `detect_compose` function that automatically detects whether your stack is running under **Podman** (`podman compose` / `podman-compose`) or **Docker** (`docker compose`), even on machines where both runtimes are installed simultaneously.

### Decision Matrix: Which Script Should I Run?

| Situation | Command to Run | Why? |
| :--- | :--- | :--- |
| **Starting a brand-new site** from `wp-starter` (`database/init.sql` does not exist yet) | `./scripts/init-wp.sh` | Boots containers, installs WordPress core, activates `custom-theme` & `custom-core`, sets permalinks, and creates the first `database/init.sql`. |
| **Fresh `git clone` of an existing project** onto a new laptop/PC (`database/init.sql` already exists) | `docker compose up -d` *(or `podman compose up -d`)* | `db_data/` does not exist yet, so MariaDB automatically imports `database/init.sql` on boot. No script needed. |
| **Before `git push`** after creating pages, menus, posts, installing plugins, or changing WP settings | `./scripts/sync-db.sh` | Dumps the live MariaDB state into `database/init.sql` so database changes travel with your Git commit. |
| **Editing only PHP, CSS, or JS files** inside `custom-theme/` or `custom-core/` | Standard `git add` & `git commit` | File changes live directly on disk; no database changes occurred. |
| **After `git pull`** on a machine that already has an older `db_data/` folder | `./scripts/reset-db.sh` | MariaDB ignores `database/init.sql` if `db_data/` already exists. `reset-db.sh` wipes stale `db_data/` and re-seeds from the pulled `database/init.sql`. |

### Internal Mechanics of Each Script

1. **`./scripts/init-wp.sh` (Bootstrap Pipeline):**
   - Checks if `db_data/` is missing or empty while stale containers are still running; if so, runs `down` first to prevent broken bind-mount healthcheck failures.
   - Starts `mariadb`, `wordpress`, and `caddy` in detached mode (`up -d`).
   - Polls up to 60 seconds for `wp_data/wp-config.php` and `wp_data/wp-settings.php` to be generated by PHP-FPM.
   - Ensures `wp_data/wp-content/uploads` exists and is owned by `33:33` (`www-data`) so media uploads work immediately without permission warnings.
   - Checks `wp core is-installed`; if false, runs `wp core install` using `WP_URL`, `WP_TITLE`, `WP_ADMIN_USER`, `WP_ADMIN_PASSWORD`, and `WP_ADMIN_EMAIL`.
   - Activates `custom-theme`, activates `custom-core`, sets permalink structure to `/%postname%/` (`--hard`), and invokes `./scripts/sync-db.sh`.

2. **`./scripts/sync-db.sh` (Export Snapshot):**
   - Executes `mariadb-dump --single-transaction --no-tablespaces` inside the running `mariadb` container and writes clean SQL output to `database/init.sql`.
   - `--single-transaction` guarantees a consistent point-in-time snapshot without locking InnoDB tables.

3. **`./scripts/reset-db.sh` (Re-Hydrate Local Database):**
   - Verifies `database/init.sql` exists before touching local data.
   - Stops all running containers (`down`).
   - Deletes `db_data/` safely across both rootless Podman (via `podman unshare rm -rf db_data`) and Docker (handling root/UID-999 owned InnoDB files automatically).
   - Starts containers (`up -d`), triggering MariaDB's `/docker-entrypoint-initdb.d/init.sql` import.

---

## 7. End-to-End Lifecycle Playbooks

### Playbook A: Starting a New Website Project from `wp-starter`

```bash
# 1. Clone wp-starter into a new project directory (avoid spaces in folder names)
git clone <url-of-wp-starter> my-client-site
cd my-client-site

# 2. (Optional) Detach starter commit history and initialize a fresh repo
rm -rf .git
git init -b main

# 3. (Optional) Customize port or credentials
cp .env.example .env

# 4. Run one-command WordPress bootstrap
./scripts/init-wp.sh

# 5. Commit your clean baseline (including database/init.sql)
git add .
git commit -m "chore: bootstrap WordPress project from wp-starter"
```

### Playbook B: Migrating a Complete Site from Desktop (PC) to Laptop

#### Step 1 — On Desktop (PC): Export & Push Everything

```bash
# 1. Ensure any media files uploaded by container UID 33:33 are readable by host Git
chmod -R a+rX wp_data/wp-content/

# 2. Export the latest MariaDB state (pages, menus, theme settings, plugin options)
./scripts/sync-db.sh

# 3. Verify database/init.sql is non-empty and check tracked files
ls -lh database/init.sql
git status

# 4. Commit and push code, media uploads, and SQL snapshot
git add .
git commit -m "feat: sync complete site build and database snapshot"
git push
```

#### Step 2 — On Laptop: Clone & Boot

**If this is the first time cloning onto the laptop:**
```bash
git clone <url-of-your-project-repo>
cd <project-folder>
docker compose up -d   # or: podman compose up -d
```
Wait ~10 seconds for MariaDB to finish importing `database/init.sql`, then open `http://localhost:8080`. Your active theme, plugins, pages, menus, and uploaded media appear immediately with no installation screen.

**If the laptop already had an older clone of the project:**
```bash
git pull
./scripts/reset-db.sh
```

### Playbook C: Installing Third-Party Plugins or Themes

1. Install and activate via WP-CLI (recommended) or upload via `wp-admin`:
   ```bash
   docker compose run --rm wpcli wp plugin install contact-form-7 --activate
   ```
2. Because `.gitignore` tracks everything in `wp_data/wp-content/plugins/` except `akismet` and `hello.php`, the new plugin directory is automatically picked up by Git.
3. Export the updated `active_plugins` option to `database/init.sql` and commit:
   ```bash
   chmod -R a+rX wp_data/wp-content/
   ./scripts/sync-db.sh
   git add .
   git commit -m "feat(plugins): install and activate contact-form-7"
   git push
   ```

### Playbook D: Handling Media Files Larger Than 100 MB

GitHub rejects pushes containing individual blobs larger than `100 MB` (e.g., high-bitrate videos or full-site `.wpress` archives). If your project includes large media assets:
1. Exclude the specific subdirectory in `.gitignore` (e.g., `wp_data/wp-content/uploads/videos/`).
2. Sync that directory directly between machines using `rsync`:
   ```bash
   rsync -avz wp_data/wp-content/uploads/videos/ user@laptop:/path/to/project/wp_data/wp-content/uploads/videos/
   ```

---

## 8. Theme & Plugin Engineering Reference

### 1. Starter Theme (`wp_data/wp-content/themes/custom-theme/`)

All PHP files enforce `declare(strict_types=1);` and block direct HTTP file access (`if (!defined('ABSPATH')) { exit; }`).

| File | Responsibility | Key Symbols & Hooks |
| :--- | :--- | :--- |
| `style.css` | Theme declaration header | `Theme Name: Custom Vibe Theme`, `Text Domain: custom-theme`, `Requires PHP: 8.1`. |
| `theme.json` | WordPress v3 design tokens | Defines `contentSize` (`760px`), `wideSize` (`1160px`), palette (`base`, `surface`, `contrast`, `muted`, `accent`), and font stacks (`system-sans`, `system-mono`). |
| `functions.php` | Core constants & module loader | Defines `CUSTOM_THEME_DIR` and `CUSTOM_THEME_URI`; loads `inc/setup.php`, `inc/assets.php`, `inc/cpt.php`. |
| `inc/setup.php` | Theme features & menus | `custom_theme_setup()` on `after_setup_theme`: enables `title-tag`, `post-thumbnails`, `custom-logo`, `html5`, `responsive-embeds`; registers `primary` and `footer` menu locations. |
| `inc/assets.php` | Cache-busted asset pipeline | `custom_theme_enqueue_assets()` on `wp_enqueue_scripts`: enqueues `style.css`, `assets/css/main.css`, and `assets/js/main.js` using `(string) filemtime(...)` as the version string so browser cache invalidates automatically on every file save. |
| `inc/cpt.php` | Custom Post Types & Taxonomies | `custom_theme_register_post_types()` on `init`: dedicated place for theme-level post type registrations. |
| `template-parts/hero.php` | Reusable UI component | Accepts typed `$args` (`badge`, `title`, `subtitle`) via `get_template_part('template-parts/hero', null, [...])` with `esc_html()` / `esc_url()` escaping. |
| `assets/css/main.css` | Base stylesheet & tokens | CSS variables (`--bg`, `--surface`, `--text`, `--muted`, `--border`, `--accent`, `--accent-hover`, `--radius`, `--container`) and layout utilities (`.container`, `.prose`, `.section`, `.post-grid`, `.card`, `.btn`). |

### 2. Core Functionality Plugin (`wp_data/wp-content/plugins/custom-core/`)

Keep **domain logic decoupled from presentation** by placing Custom Post Types that hold business data, custom database queries, shortcodes, WP-Cron schedules, and custom REST endpoints inside `custom-core.php` rather than `functions.php`. Switching or redesigning themes later will never break your site's data structures or API routes.

- **Built-in Sample Endpoint:** `GET /wp-json/custom/v1/health`
  - Returns JSON: `{"status": "ok", "timestamp": "2026-12-09T11:00:00+00:00"}`
  - Registered via `rest_api_init` using `register_rest_route('custom/v1', '/health', ...)`.

---

## 9. WP-CLI Operations Cookbook

The `wpcli` service runs as `www-data` (`33:33`) under the `tools` profile. Always pass `wp` as the first command argument after `wpcli` (`docker compose run --rm wpcli wp ...`, or substitute `podman compose` if using Podman).

```bash
# --- Pages & Posts ---
docker compose run --rm wpcli wp post create \
  --post_type=page \
  --post_title="About" \
  --post_name="about" \
  --post_status=publish

# Set a static page as the homepage
docker compose run --rm wpcli wp option update show_on_front page
docker compose run --rm wpcli wp option update page_on_front $(docker compose run --rm wpcli wp post list --post_type=page --name=about --field=ID)

# --- Navigation Menus ---
docker compose run --rm wpcli wp menu create "Main Menu"
docker compose run --rm wpcli wp menu location assign main-menu primary
docker compose run --rm wpcli wp menu item add-custom main-menu "Home" "http://localhost:8080/"
docker compose run --rm wpcli wp menu item add-post main-menu $(docker compose run --rm wpcli wp post list --post_type=page --name=about --field=ID)

# --- Plugins & Themes ---
docker compose run --rm wpcli wp theme list
docker compose run --rm wpcli wp plugin list
docker compose run --rm wpcli wp plugin install seo-by-rank-math --activate

# --- URL Search & Replace (Safe for Serialized PHP Arrays) ---
docker compose run --rm wpcli wp search-replace 'http://localhost:8080' 'http://localhost:8081' --all-tables

# --- Permalinks & Cache ---
docker compose run --rm wpcli wp rewrite structure '/%postname%/' --hard
docker compose run --rm wpcli wp cache flush
```

---

## 10. AI-Assisted Development with Serena MCP

This repository ships with `.serena/project.yml` and `.serena/memories/architecture.md` pre-configured for **Serena MCP** (`oraios/serena`):

- **Scoped LSP Indexing (`ls_workspace_folders`):** `intelephense` indexes only `./wp_data/wp-content/themes/custom-theme` and `./wp_data/wp-content/plugins/custom-core`, skipping thousands of WordPress core files in `wp-admin/` and `wp-includes/`.
- **Ignored Runtime Paths (`ignored_paths`):** `db_data/**`, `caddy_data/**`, `caddy_config/**`, and `database/**` are excluded from file search and symbol scanning.
- **Persistent Project Memory:** `.serena/memories/architecture.md` is tracked in Git so every new AI session immediately inherits the project rules.

### 1. Start Serena MCP Server (Streamable HTTP)

*(Ensure your project directory path contains no spaces, or always quote `"$(pwd)"`.)*

```bash
serena start-mcp-server \
  --transport streamable-http \
  --host 127.0.0.1 \
  --port 8001 \
  --project "$(pwd)"
```

*(Do not pass `--context ide-assistant` when connecting a web-based AI client, as that context disables file-editing and shell execution tools.)*

### 2. Optional: Expose to Web AI Clients via Cloudflare Tunnel

To connect **Gemini Web**, **ChatGPT Web**, or **Claude Web**:
1. Route a Cloudflare Tunnel public hostname (e.g., `https://<your-mcp-subdomain>`) to `http://localhost:8001`.
2. In Cloudflare Zero Trust under **Additional application settings -> HTTP Settings**, set **HTTP Host Header** to `localhost:8001` (prevents `HTTP 421 Invalid Host header` caused by the MCP SDK's DNS rebinding protection).
3. Register `https://<your-mcp-subdomain>/mcp` as a custom MCP connector in your web AI client.

### 3. Recommended Session Guardrail Prompt

```markdown
You are connected to a containerized code-first WordPress starter repository via Serena MCP. Follow these rules:
1. Edit theme code strictly inside `wp_data/wp-content/themes/custom-theme/` and business logic/APIs inside `wp_data/wp-content/plugins/custom-core/`.
2. Never scan or modify `wp_data/wp-admin/`, `wp_data/wp-includes/`, `db_data/`, or `database/init.sql` directly.
3. Prefer symbolic PHP tools (`get_symbols_overview`, `find_symbol`, `replace_symbol_body`) over reading full files.
4. Use `docker compose run --rm wpcli wp <command>` (or `podman compose`) via shell execution to create pages, configure menus, or update options instead of asking me to click through `wp-admin`.
```

---

## 11. Production Deployment & Security Hardening

When deploying a completed WordPress site to a production VPS or managed WordPress host:

1. **Export a clean database snapshot locally:**
   ```bash
   ./scripts/sync-db.sh
   ```
2. **Deploy custom code and media assets:**
   - Upload `wp_data/wp-content/themes/custom-theme/`, `wp_data/wp-content/plugins/custom-core/`, any installed third-party plugins, and `wp_data/wp-content/uploads/` into the production server's `wp-content/` directory.
3. **Import database and rewrite URLs safely:**
   - Import `database/init.sql` into the production MySQL/MariaDB instance.
   - Run WP-CLI `search-replace` (which properly deserializes and re-serializes PHP arrays/objects in `wp_options` and `wp_postmeta`):
     ```bash
     wp search-replace 'http://localhost:8080' 'https://<your-production-domain>' --all-tables --precise
     wp rewrite flush --hard
     wp cache flush
     ```
4. **Harden production `wp-config.php`:**
   - Disable debug logging and theme/plugin file editing in `wp-admin`:
     ```php
     define('WP_DEBUG', false);
     define('WP_DEBUG_LOG', false);
     define('WP_DEBUG_DISPLAY', false);
     define('DISALLOW_FILE_EDIT', true);
     define('FORCE_SSL_ADMIN', true);
     ```
   - Regenerate fresh cryptographic authentication keys and salts (`wp config shuffle-salts`).
   - Enforce standard permissions (`755` for directories, `644` for files, `600` for `wp-config.php`).

---

## 12. Troubleshooting Matrix

| Symptom / Error Message | Root Cause | Exact Fix |
| :--- | :--- | :--- |
| **`/usr/local/bin/docker-entrypoint.sh: exec: line 11: core: not found`** | `wordpress:cli` entrypoint only auto-prepends `wp` if the first argument starts with `-` or equals `wp`. | Always include `wp` after `wpcli`: `docker compose run --rm wpcli wp core is-installed`. |
| **`dependency failed to start: container ...-mariadb-1 is unhealthy`** (`Access denied for user 'root'@'localhost'`) | `db_data/` was deleted on the host while the `mariadb` container was still running, severing `/var/lib/mysql/.my-healthcheck.cnf`. | Run `docker compose down` (or `./scripts/reset-db.sh` / `./scripts/init-wp.sh`), which stops stale containers before recreating `db_data/`. |
| **Fresh clone on another machine opens the WordPress installation wizard** | Either `database/init.sql` was never generated/committed on the first machine (`./scripts/sync-db.sh`), or `git pull` was run on an existing clone without resetting `db_data/`. | On Machine A: run `./scripts/sync-db.sh`, commit `database/init.sql`, and `git push`. On Machine B: run `git pull && ./scripts/reset-db.sh`. |
| **`Permission denied` when Git reads `uploads/` or host deletes `db_data/` / `wp_data/`** | Container processes write files as UID `33` (`www-data`) or UID `999` (`mysql`), which map to subordinate UIDs under rootless Podman or `root`/system UIDs under Docker. | Run `chmod -R a+rX wp_data/wp-content/` before `git add`. To delete `db_data/`, use `./scripts/reset-db.sh` (or `podman unshare rm -rf db_data` on Podman). |
| **Scripts fail with `no such container` when both Docker and Podman are installed** | One runtime has the containers running while the other daemon is idle. | Fixed in `scripts/*.sh`: `detect_compose` now checks which runtime actually has active project containers before selecting `podman compose` or `docker compose`. |
| **`Bind for 0.0.0.0:8080 failed: port is already allocated`** | Another local container or web server is already listening on port `8080`. | Copy `.env.example` to `.env`, change `WP_PORT=8081`, and run `docker compose up -d`. |
| **`Warning: Unable to create directory wp-content/uploads/YYYY/MM`** | Host-created `wp_data/wp-content/uploads` directory is not writable by container UID `33:33`. | Run `./scripts/init-wp.sh` or `docker compose run --rm --user root --entrypoint sh wpcli -c "chown -R 33:33 /var/www/html/wp-content/uploads"`. |
| **`413 Request Entity Too Large` when uploading themes, plugins, or media** | Upload exceeds PHP's `upload_max_filesize` or `post_max_size`. | Increase limits in `uploads.ini` and restart PHP-FPM: `docker compose restart wordpress`. |
| **`HTTP 421 Invalid Host header` on Cloudflare Tunnel MCP URL** | MCP SDK rejects non-localhost `Host` headers due to DNS rebinding protection. | Set **HTTP Host Header** to `localhost:8001` in Cloudflare Tunnel's HTTP Settings for your public hostname. |
| **Debugging PHP fatal errors or blank screens** | `WP_DEBUG_DISPLAY` is `false` while `WP_DEBUG_LOG` is `true`. | Inspect the live PHP error log at `wp_data/wp-content/debug.log`. |
