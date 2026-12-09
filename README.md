# `wp-starter` — Code-First, Reproducible WordPress Starter Kit

A containerized, zero-bloat WordPress starter repository (**Caddy + PHP-FPM + MariaDB + WP-CLI**) engineered for **code-first theme/plugin development**, **deterministic multi-device Git synchronization**, and **AI-assisted coding via Serena MCP**.

---

## Why `wp-starter`?

Standard WordPress setups suffer from two major friction points for software engineers:

1. **The Dual-State Problem (Stateless Code vs. Stateful Database):** Committing `wp-content/` to Git captures PHP/CSS/JS files, while pages, menus, theme activations, and site options live inside MySQL/MariaDB. Cloning the repository on another machine normally forces you through the `wp-admin/install.php` setup wizard from scratch.
2. **Page-Builder & Core Bloat:** Visual builders store serialized layout blobs in `wp_postmeta`, slowing down rendering and making code review or AI-assisted refactoring nearly impossible.

`wp-starter` solves both problems out of the box:

- **Deterministic "Clone & Boot" Workflow:** MariaDB automatically hydrates from `database/init.sql` via `/docker-entrypoint-initdb.d` whenever `db_data/` is empty. Helper scripts (`sync-db.sh` and `reset-db.sh`) make database state versionable in Git without ever committing binary database files.
- **Modular, Zero-Bloat Codebase:** Ships with a clean, strict-typed starter theme (`custom-theme` using `theme.json` v3) and a decoupled functionality plugin (`custom-core`), free of third-party page builders.
- **Pre-Scoped LSP & AI Agent Ready:** Configured with `.serena/project.yml` so `intelephense` indexes only `custom-theme` and `custom-core`—avoiding slow WordPress core indexing and context window pollution.
- **Docker & Rootless Podman Compatible:** Avoids hardcoded container names (allowing multiple projects to run side by side on different ports) and handles SELinux volume labels (`:z` / `:Z`) plus rootless Podman subuid cleanup automatically.

---

## System Architecture

```mermaid
flowchart TD
    subgraph Host["Host Machine (Git Repository)"]
        GIT["Git Tracked Files<br/>(compose.yaml, scripts/, database/init.sql,<br/>custom-theme/, custom-core/, uploads/)"]
        IGN["Git Ignored Runtime State<br/>(wp_data/ core, db_data/, caddy_data/, .env)"]
        SRN["Serena MCP Server (Optional)<br/>(PHP Intelephense LSP on 127.0.0.1:8001)"]
    end

    subgraph Containers["Compose Stack"]
        CAD["Caddy (Alpine)<br/>Reverse Proxy & Static File Server<br/>Host Port :8080 -> :80"]
        PHP["WordPress (PHP-FPM)<br/>Application Runtime + uploads.ini"]
        MDB["MariaDB (LTS)<br/>Auto-seeds from database/init.sql"]
        CLI["WP-CLI (Profile: tools)<br/>On-demand CLI Automation"]
    end

    Browser["Browser / REST Client"] -->|"HTTP :8080"| CAD
    CAD -->|"FastCGI :9000"| PHP
    PHP -->|"TCP :3306"| MDB
    CLI -.->|"wp core / post / menu / option"| MDB
    CLI -.->|"Read / Write"| GIT
    SRN <-->|"AST / Symbol Edits"| GIT
```

---

## Repository Structure

```text
wp-starter/
├── compose.yaml                     # Service definitions: mariadb, wordpress (fpm), caddy, wpcli
├── .env.example                     # Optional environment variable overrides (port & DB credentials)
├── .gitignore                       # Ignores WP core, db_data/, caddy state; tracks custom code & SQL dump
├── .gitattributes                   # Enforces LF line endings across OS environments
├── uploads.ini                      # PHP runtime limits (512M memory, 128M max upload/post size)
├── database/
│   ├── .gitkeep                     # Keeps directory tracked before first database export
│   └── init.sql                     # Text-based SQL snapshot auto-imported on fresh container boot
├── scripts/
│   ├── init-wp.sh                   # One-command bootstrap for a brand-new WordPress installation
│   ├── sync-db.sh                   # Exports active MariaDB state to database/init.sql before git push
│   └── reset-db.sh                  # Wipes db_data/ and re-seeds from database/init.sql after git pull
├── .serena/
│   ├── project.yml                  # Scopes PHP LSP strictly to custom-theme & custom-core
│   └── memories/
│       └── architecture.md          # Architectural conventions loaded automatically by Serena MCP
└── wp_data/
    └── wp-content/
        ├── themes/
        │   └── custom-theme/        # Modular code-first starter theme
        │       ├── style.css        # Theme metadata header
        │       ├── theme.json       # WordPress v3 design tokens (layout widths, palette, typography)
        │       ├── functions.php    # Strict-typed module loader
        │       ├── inc/
        │       │   ├── setup.php    # Theme supports (title-tag, thumbnails, HTML5) & nav menus
        │       │   ├── assets.php   # Cache-busted CSS/JS enqueueing via filemtime()
        │       │   └── cpt.php      # Custom Post Type & taxonomy registration hook
        │       ├── template-parts/
        │       │   └── hero.php     # Reusable parameterized hero component
        │       ├── front-page.php   # Homepage template
        │       ├── index.php        # Archive / fallback loop template
        │       ├── single.php       # Single post template
        │       ├── page.php         # Static page template
        │       ├── 404.php          # Custom 404 error template
        │       └── assets/
        │           ├── css/main.css # Clean CSS custom properties & responsive grid
        │           └── js/main.js   # Frontend JavaScript entry point
        ├── plugins/
        │   └── custom-core/         # Decoupled business logic & custom REST API plugin
        │       └── custom-core.php  # Includes sample GET /wp-json/custom/v1/health endpoint
        └── uploads/                 # Media uploads directory (tracked in Git)
```

---

## Prerequisites

- **Container Runtime:** Docker Engine (with `docker compose` v2) **or** Podman (with `podman compose` / `podman-compose`).
- **Shell:** POSIX-compatible shell (`bash`) for helper scripts (`scripts/*.sh`).
- **Optional (for AI-assisted coding):**
  - `intelephense` (`npm install -g intelephense`)
  - `serena-agent` (`uv tool install --from git+https://github.com/oraios/serena serena-agent`)

---

## Getting Started

Choose the workflow that matches how you are using this repository:

### Workflow A: Starting a Brand-New Site from This Template

Use this flow when creating a new WordPress project from `wp-starter` for the first time (before `database/init.sql` exists):

```bash
# 1. Clone the starter repository into your new project folder
git clone <url-of-wp-starter> my-wordpress-site
cd my-wordpress-site

# 2. (Optional) Customize port or database credentials
cp .env.example .env

# 3. Bootstrap containers, install WordPress core, activate custom-theme & custom-core,
#    configure pretty permalinks, and generate initial database/init.sql
./scripts/init-wp.sh
```

Once complete, verify the running stack:

- **Frontend:** `http://localhost:8080`
- **WP Admin:** `http://localhost:8080/wp-admin` (Default credentials: `admin` / `admin123`)
- **Custom REST Health Check:** `http://localhost:8080/wp-json/custom/v1/health`

*(Optional) Reset Git history if starting a fresh repository from this starter:*
```bash
rm -rf .git
git init
git add .
git commit -m "chore: initial WordPress project from wp-starter"
```

---

### Workflow B: Cloning an Existing Project on Another Machine

Use this flow when cloning a project repository that already has `database/init.sql` committed:

```bash
git clone <url-of-your-project-repo>
cd <project-folder>
docker compose up -d
```

**What happens automatically on boot:**
1. `compose.yaml` falls back to built-in default values if `.env` is absent—no manual `.env` creation required for default setups.
2. `mariadb` detects an empty `db_data/` volume and executes `database/init.sql` via `/docker-entrypoint-initdb.d`.
3. `wordpress` (`php-fpm`) populates WordPress core files into `wp_data/` while preserving your tracked `wp_data/wp-content/` directory.
4. `caddy` serves the live site immediately at `http://localhost:8080` with all pages, menus, settings, theme, and plugins intact.

---

## Environment Configuration & Multi-Project Isolation

`compose.yaml` defines sensible defaults for every variable, so `.env` is strictly optional. Create `.env` from `.env.example` whenever you want to customize settings or run multiple `wp-starter` projects simultaneously:

| Variable | Default | Description |
| :--- | :--- | :--- |
| `WP_PORT` | `8080` | Host port mapped to Caddy HTTP (`80`). Also injected into `WP_HOME` and `WP_SITEURL`. |
| `DB_ROOT_PASSWORD` | `rootpassword` | MariaDB `root` user password. |
| `DB_NAME` | `wordpress` | Application database name. |
| `DB_USER` | `wp_user` | Application database user. |
| `DB_PASSWORD` | `wp_password` | Application database password. |

### Running Multiple Projects Side by Side

Because `compose.yaml` omits hardcoded `container_name` directives, Docker/Podman namespaces containers automatically by directory name. To run a second WordPress project concurrently without port conflicts:

```bash
cp .env.example .env
sed -i 's/WP_PORT=8080/WP_PORT=8081/' .env
docker compose up -d
```

*(Note: If you change `WP_PORT` on an already-seeded database, update the stored URLs in the database once via WP-CLI: `docker compose run --rm wpcli wp search-replace 'http://localhost:8080' 'http://localhost:8081'`.)*

---

## Database Version Control & Multi-Device Sync Workflow

Binary MariaDB files inside `db_data/` are excluded from Git because live InnoDB tablespaces cannot be safely snapshotted while `mariadbd` is running. Instead, database state is tracked as a deterministic SQL dump in `database/init.sql`:

| Action | Command | What It Does |
| :--- | :--- | :--- |
| **Before `git push`** | `./scripts/sync-db.sh` | Runs `mariadb-dump --single-transaction` inside the running `mariadb` container and writes a clean SQL snapshot to `database/init.sql`. |
| **After `git pull`** | `./scripts/reset-db.sh` | Stops containers, removes stale `db_data/` (handling rootless Podman subuid permissions automatically), and restarts the stack so MariaDB re-imports the updated `database/init.sql`. |

### Typical Cross-Device Routine

**On Machine A (after creating pages, menus, or editing theme/plugin code):**
```bash
./scripts/sync-db.sh
git add .
git commit -m "feat: add landing page sections and update navigation"
git push
```

**On Machine B (pulling latest changes):**
```bash
git pull
./scripts/reset-db.sh
```

---

## Theme & Plugin Development Architecture

### 1. Theme (`wp_data/wp-content/themes/custom-theme/`)

- **Modular PHP Loading (`functions.php`):** Keeps `functions.php` minimal by delegating setup hooks (`inc/setup.php`), asset loading (`inc/assets.php`), and post types (`inc/cpt.php`) into separate files under `inc/`.
- **Automatic Cache-Busting (`inc/assets.php`):** Enqueues `assets/css/main.css` and `assets/js/main.js` using `filemtime()` as the asset version string, ensuring browser caches invalidate immediately whenever files are edited.
- **Design Tokens (`theme.json`):** Uses WordPress `theme.json` schema v3 to define content widths (`760px` / `1160px`), color palette slugs (`base`, `surface`, `contrast`, `muted`, `accent`), and system font stacks.
- **Component Templates (`template-parts/`):** Pass typed `$args` arrays to `get_template_part()` (see `template-parts/hero.php` and `front-page.php`) instead of duplicating markup across templates.

### 2. Core Functionality Plugin (`wp_data/wp-content/plugins/custom-core/`)

Keep **domain logic independent of visual presentation** by placing Custom Post Types, custom database queries, shortcodes, cron jobs, and REST API endpoints inside `custom-core.php` rather than `functions.php`. If you redesign or swap the theme later, your site's data structures and API routes remain intact.

---

## Headless Automation via WP-CLI

The `wpcli` service runs under the `tools` Compose profile (`user: 33:33` matching `www-data`), allowing you to manage WordPress entirely from the terminal without installing PHP or WP-CLI on your host machine:

```bash
# Create and publish a new static page
docker compose run --rm wpcli wp post create   --post_type=page   --post_title="About"   --post_name="about"   --post_status=publish

# Create a primary navigation menu and assign it to the theme's 'primary' location
docker compose run --rm wpcli wp menu create "Main Menu"
docker compose run --rm wpcli wp menu location assign main-menu primary
docker compose run --rm wpcli wp menu item add-custom main-menu "Home" "http://localhost:8080/"
docker compose run --rm wpcli wp menu item add-post main-menu $(docker compose run --rm wpcli wp post list --post_type=page --name=about --field=ID)

# Install and activate a plugin from WordPress.org
docker compose run --rm wpcli wp plugin install seo-by-rank-math --activate

# Inspect active options or registered rewrite rules
docker compose run --rm wpcli wp option get blogname
docker compose run --rm wpcli wp rewrite list
```

---

## AI-Assisted Development ("Vibe Coding") with Serena MCP

This repository includes `.serena/project.yml` pre-configured for **Serena MCP** (`oraios/serena`):

- **`ls_workspace_folders` Scoped to Custom Code:** `intelephense` indexes only `./wp_data/wp-content/themes/custom-theme` and `./wp_data/wp-content/plugins/custom-core`, skipping thousands of WordPress core files in `wp-admin/` and `wp-includes/`.
- **Persistent Project Memory:** `.serena/memories/architecture.md` is tracked in Git so any new AI chat session immediately knows the project layout and WP-CLI conventions.

### 1. Start Serena MCP Server (Streamable HTTP)

```bash
serena start-mcp-server   --transport streamable-http   --host 127.0.0.1   --port 8001   --project "$(pwd)"
```

*(Never pass `--context ide-assistant` when connecting a web AI client, as that flag disables file-writing and shell execution tools).*

### 2. Optional: Expose to Web AI Clients via Cloudflare Tunnel

If connecting **Gemini Web**, **ChatGPT Web**, or **Claude Web**:
1. Point a Cloudflare Tunnel public hostname (e.g., subdomain `wp-mcp` on your domain) to `http://localhost:8001`.
2. Under **Additional application settings -> HTTP Settings**, set **HTTP Host Header** to `localhost:8001` (prevents `HTTP 421 Invalid Host header` from MCP's DNS rebinding protection).
3. Register `https://<your-mcp-subdomain>/mcp` as a custom connector in your AI web client.

### 3. Recommended Session Guardrail Prompt

```markdown
You are connected to a containerized code-first WordPress starter repository via Serena MCP. Follow these rules:
1. Edit theme code strictly inside `wp_data/wp-content/themes/custom-theme/` and business logic/APIs inside `wp_data/wp-content/plugins/custom-core/`.
2. Never scan or modify `wp_data/wp-admin/`, `wp_data/wp-includes/`, `db_data/`, or `database/init.sql` directly.
3. Use symbolic PHP tools (`get_symbols_overview`, `find_symbol`, `replace_symbol_body`) rather than reading entire files.
4. Use `docker compose run --rm wpcli wp <command>` via shell execution to create pages, configure menus, or update options instead of asking me to click through `wp-admin`.
```

---

## Deploying to Production

When deploying a completed site to a production VPS or managed WordPress host:

1. **Export the final local database:**
   ```bash
   ./scripts/sync-db.sh
   ```
2. **Transfer code and media assets:**
   - Upload `wp_data/wp-content/themes/custom-theme/`, `wp_data/wp-content/plugins/custom-core/`, and `wp_data/wp-content/uploads/` to the production `wp-content/` directory (or deploy via Git/CI).
3. **Import database & rewrite site URLs:**
   - Import `database/init.sql` into the production MySQL/MariaDB database.
   - Replace local URLs with your production domain using WP-CLI:
     ```bash
     wp search-replace 'http://localhost:8080' 'https://<your-production-domain>' --all-tables
     wp rewrite flush --hard
     ```
4. **Harden production configuration:**
   - Ensure `WP_DEBUG` is set to `false` in production `wp-config.php`.
   - Use strong, unique credentials and WordPress security salts.

---

## Troubleshooting

| Symptom | Root Cause | Solution |
| :--- | :--- | :--- |
| **`Bind for 0.0.0.0:8080 failed: port is already allocated`** | Another local service or container is occupying port `8080`. | Copy `.env.example` to `.env`, set `WP_PORT=8081` (or any free port), and run `docker compose up -d`. |
| **Database changes from `git pull` do not appear locally** | MariaDB only runs `/docker-entrypoint-initdb.d/*.sql` when `db_data/` is empty. | Run `./scripts/reset-db.sh` to wipe local `db_data/` and re-import `database/init.sql`. |
| **`Permission denied` when deleting `db_data/` or `wp_data/` on Linux** | Rootless Podman maps container UIDs (`999` / `33`) to subordinate host UIDs. | Use `./scripts/reset-db.sh` (which automatically invokes `podman unshare rm -rf`), or run `podman unshare rm -rf db_data wp_data`. |
| **`413 Request Entity Too Large` or PHP upload timeout** | Exceeding default upload limits. | Edit `uploads.ini` (`upload_max_filesize`, `post_max_size`, `max_execution_time`) and restart PHP-FPM: `docker compose restart wordpress`. |
| **`HTTP 421 Invalid Host header` via Cloudflare Tunnel** | MCP SDK rejects non-localhost `Host` headers due to DNS rebinding protection. | Set **HTTP Host Header** to `localhost:8001` in Cloudflare Tunnel's HTTP Settings for your public hostname. |
