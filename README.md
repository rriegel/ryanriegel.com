# ryanriegel.com

Personal website and blog built with Rails 8.1 API + PostgreSQL.

## Purpose

A custom-built blog platform for publishing media, articles, tutorials, and thoughts. Built from scratch to bring my Rails experience to my personal projects and have full control over the content management system.

## Tech Stack

- **Backend**: Ruby on Rails 8.1.3 (API mode)
- **Frontend**: Astro (server-side rendering)
- **Database**: PostgreSQL 16 (via Docker)
- **Testing**: RSpec with FactoryBot
- **Deployment**: AWS (planned)

## Prerequisites

- Ruby 3.4.1 (managed via rbenv)
- Node.js 22+ and npm
- Docker (for PostgreSQL)
- Bundler

## Quick Start

Use the Makefile for unified start/stop commands:

```bash
make dev        # Start everything (DB + Rails + Astro)
make stop       # Stop all services
make status     # Check what's running
make test       # Run test suite
```

Run `make help` for all available commands.

## Local Development Setup (First Time)

### 1. Start PostgreSQL via Docker

```bash
docker run -d \
  --name ryanriegel-com-db \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=ryanriegel_com_development \
  -p 5434:5432 \
  postgres:16-alpine
```

Note: Port 5434 is used to avoid conflicts with other projects

### 2. Set up environment variables

Add to your `~/.bashrc` or `~/.zshrc`:

```bash
export DATABASE_PASSWORD=***
```

Then reload your shell or run `source ~/.bashrc`.

### 3. Install dependencies

```bash
bundle install
```

### 4. Create and migrate the database

```bash
rails db:create
rails db:migrate
```

### 5. Start the Rails server

```bash
rails server
```

The API will be available at `http://localhost:3000`.

### 6. Set up the frontend

```bash
cd frontend
npm install
cp .env.example .env
npm run dev
```

The frontend will be available at `http://localhost:4321`.

## Frontend Commands

All frontend commands must be run from the `frontend/` directory:

```bash
cd frontend

# Development server (hot reload)
npm run dev

# Production build
npm run build

# Preview production build locally
npm run preview

# Type checking
npm run check
```

## Daily Development (Already Set Up)

Use the Makefile for unified start/stop:

```bash
make dev        # Start everything
make stop       # Stop everything
make status     # Check what's running
```

### Manual Start/Stop (if needed)

If you prefer to start services individually:

```bash
# Start database only
make db

# Start Rails only
make backend

# Start Astro only
make frontend
```

### Stopping Services

Instead of manually hunting down processes with `lsof`, use:

```bash
make stop       # Stops Rails, Astro, and database
make status     # Verify everything is shut down
```

If services are still lingering:

```bash
# Force kill by port
lsof -ti :3000 | xargs kill -9
lsof -ti :4321 | xargs kill -9

# Or use the clean target
make clean      # Stops services and removes containers
```

### Useful Docker commands

```bash
# Check if the database is running
docker ps | grep ryanriegel-com-db

# View database logs
docker logs ryanriegel-com-db

# Connect to the database directly
PGPASSWORD=*** psql -h 127.0.0.1 -p 5434 -U postgres -d ryanriegel_com_development
```

### If the database password stops working

The password is only set on first container creation. If it drifts, reset it:

```bash
docker exec -it ryanriegel-com-db psql -U postgres -c "ALTER USER postgres PASSWORD 'postgres';"
```

## Running Tests

Before running tests for the first time, create and migrate the test database:

```bash
RAILS_ENV=test bin/rails db:create db:migrate
```

Then run the test suite:

```bash
bundle exec rspec
```

The test suite includes:
- Model specs (validations, associations, scopes)
- Request specs (API endpoints)
- Factory definitions for test data

## Seed Data

The seeds file creates realistic test data for local development — categories, tags, published/draft posts, and an admin user.

### Create seed data

```bash
bin/rails db:seed
```

This is idempotent — running it multiple times won't create duplicates (uses `find_or_create_by!`).

### Reset everything (drop, recreate, seed)

```bash
bin/rails db:seed:reseed
```

This runs `db:drop`, `db:create`, `db:migrate`, and `db:seed` in sequence. Use this when you want a clean slate.

### Remove seed data without dropping the database

```bash
bin/rails db:seed:destroy
```

This deletes all seeded records (posts, tags, categories, users) while preserving your database and migrations.

### What gets seeded

| Resource   | Count | Details                                                        |
|------------|-------|----------------------------------------------------------------|
| User       | 1 (dev/test only) | `admin@example.com` / `admin!!1` — **skipped in production** (use console) |
| Categories | 5     | Engineering, DevOps, Ruby on Rails, JavaScript, Personal       |
| Tags       | 14    | ruby, rails, typescript, astro, docker, aws, testing, etc.     |
| Posts      | 25    | 21 published + 4 drafts, with realistic HTML body content      |

### Adding test media

Drop test media files in `db/seeds/media/`:

```
db/seeds/media/
├── cover_images/     # 6 cover images (cover-01.jpg through cover-06.jpg)
│   ├── cover-01.jpg  # 1200x630px recommended (16:9)
│   ├── cover-02.jpg
│   └── ...
├── inline/           # Inline media for post bodies
│   ├── image-01.jpg
│   ├── video-01.mp4
│   └── audio-01.mp3
└── README.md
```

The seed script automatically attaches cover images to posts 1, 3, 5, 8, 10, and 13. If files don't exist, they're skipped gracefully.

See `db/seeds/media/README.md` for details.

### Admin login

Admin accounts are **not** created via the API — self-registration was removed
for deployment security. Create or remove admins with one-off console commands
(on the machine with Ruby and database access):

```bash
bin/rails console

# Create an admin
User.create!(email: "you@example.com", password: "CHANGE_ME", password_confirmation: "CHANGE_ME")

# Remove an admin
User.find_by!(email: "old@example.com").destroy!
```

For local development, the seed admin `admin@example.com` (see Seed Data
below) is convenient; it is not created in production (`Rails.env.production?`
guard in `db/seeds.rb`) — create real admins with the console commands above.

## Project Structure

```
app/
  controllers/  # API controllers
  models/       # ActiveRecord models
    post.rb     # Blog posts
    category.rb # Post categories
    tag.rb      # Post tags
config/
  database.yml  # PostgreSQL configuration
db/
  migrate/      # Database migrations
frontend/
  src/
    layouts/    # Astro layouts (base HTML structure)
    pages/      # Astro pages (routes)
      index.astro      # Homepage
      about.astro      # About page
      404.astro        # 404 page
      blog/
        index.astro    # Blog listing
        [slug].astro   # Individual post
    lib/
      api.ts           # API client (typed fetch functions)
    components/        # Reusable Astro components
spec/
  factories/    # FactoryBot definitions
  models/       # Model specs
  requests/     # API request specs
```

## Database Schema

- **posts**: title, slug, body, excerpt, status (draft/published), published_at, category_id
- **categories**: name, slug
- **tags**: name, slug
- **post_tags**: join table (post_id, tag_id)

## Development Workflow

1. Create a feature branch
2. Write tests first (TDD)
3. Implement the feature
4. Run `bundle exec rspec` to verify
5. Commit and push

## Deployment

Production runs on a single Hetzner CAX11 VPS (ARM64, Ubuntu 24.04) deployed
with **Kamal 2** from a clean `main` checkout. Three pieces on the box:
`kamal-proxy` (TLS via Let's Encrypt, host/path routing, zero-downtime rolls),
two apps (`blog-web` Astro SSR as the host-default, `blog-rails` Rails API on
`/api` + `/rails/active_storage`), and a private `postgres` accessory.

```bash
kamal deploy                                # blog-rails (backend changes)
kamal deploy -c config/deploy-web.yml       # blog-web (frontend changes)
kamal rollback                              # previous version
kamal rollback -c config/deploy-web.yml
```

- Config: `config/deploy.yml` (Rails + postgres accessory) and
  `config/deploy-web.yml` (Astro, host-default + TLS).
- Secrets live in `.kamal/secrets` (gitignored) — see `kamal secrets print`.
- Media lives in Cloudflare R2 (`config/storage.yml`, ActiveStorage service
  `:production`); the box holds no irreplaceable state except Postgres.
- `main` is PR-protected: CI gates merges, and migrations run automatically on
  deploy (`db:prepare` in the container entrypoint).

### Database backups

Nightly `pg_dump` of the Postgres accessory → Cloudflare R2 backup bucket, via
`script/backup.sh` + the systemd timer in `script/systemd/`.

One-time box setup (as root on the VPS):

```bash
# 1. AWS CLI v2 (S3 client for R2) + script. Ubuntu 24.04 (noble) has NO
#    awscli apt package — install the official v2 bundle (arm64 build).
apt-get update && apt-get install -y unzip
curl -sS https://awscli.amazonaws.com/awscli-exe-linux-aarch64.zip -o /tmp/awscli.zip
unzip -q /tmp/awscli.zip -d /tmp && /tmp/aws/install
rm -rf /tmp/aws /tmp/awscli.zip && aws --version   # /usr/local/bin/aws
install -m 700 script/backup.sh /usr/local/bin/ryanriegel-backup.sh

# 2. Backup env file (root-only). R2 token must cover BOTH buckets;
#    bucket ryanriegel-com-backups needs a 30-day object lifecycle rule.
cat > /root/.env.backup <<'EOF'
POSTGRES_PASSWORD=...
R2_BACKUP_BUCKET=ryanriegel-com-backups
R2_ACCESS_KEY_ID=...
R2_SECRET_ACCESS_KEY=...
R2_ENDPOINT=https://<account-id>.r2.cloudflarestorage.com
EOF
chmod 600 /root/.env.backup

# 3. systemd units
install -m 644 script/systemd/ryanriegel-backup.service /etc/systemd/system/
install -m 644 script/systemd/ryanriegel-backup.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now ryanriegel-backup.timer
systemctl list-timers ryanriegel-backup.timer

# 4. First run + proof it landed
systemctl start ryanriegel-backup.service
journalctl -u ryanriegel-backup.service -n 20 --no-pager
```

Retention: R2 has no S3-style bucket versioning, so every dump gets its own
timestamped key (`pgsql/<UTC timestamp>.sql.gz`, never overwritten) and an
age-based R2 Object lifecycle rule prunes old objects (30 days). Optionally add
a bucket-lock policy for a hard undeletable window.

Restore drill (weekly, the actual control): pull the latest key, load into a
scratch Postgres, and check the data is really there.

```bash
set -a; . /root/.env.backup; set +a          # R2_* / POSTGRES_PASSWORD vars
# the AWS CLI reads AWS_* names, not R2_* — map them for interactive use
# (script/backup.sh does this itself when it uploads)
export AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID" \
       AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY" \
       AWS_DEFAULT_REGION=auto
LATEST=$(aws --endpoint-url "$R2_ENDPOINT" --region auto \
  s3 ls "s3://$R2_BACKUP_BUCKET/pgsql/" | sort | tail -1 | awk '{print $4}')
aws --endpoint-url "$R2_ENDPOINT" --region auto \
  s3 cp "s3://$R2_BACKUP_BUCKET/pgsql/$LATEST" /tmp/restore.sql.gz
docker run -d --name pg-restore -e POSTGRES_PASSWORD=scratch postgres:16-alpine
until docker exec pg-restore pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done
docker exec pg-restore createdb -U postgres ryanriegel_com_production
gunzip -c /tmp/restore.sql.gz | \
  docker exec -i pg-restore psql -U postgres -d ryanriegel_com_production
docker exec pg-restore psql -U postgres -d ryanriegel_com_production \
  -c "SELECT count(*) FROM posts;"
docker rm -f pg-restore
```

## Notes

- Database runs on port 5434 (not default 5432) to avoid conflicts with other projects
- All secrets are managed via environment variables
- The project uses PostgreSQL exclusively (no SQLite)
