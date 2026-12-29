# ryanriegel.com

Personal website and blog — Rails 8.1 API + Astro SSR frontend on PostgreSQL, deployed to a single Hetzner VPS with Kamal 2.

## Stack

- **Backend** — Ruby on Rails 8.1 (API mode), Ruby 3.3 (`.ruby-version`)
- **Frontend** — Astro SSR, Node 22
- **Database** — PostgreSQL 16
- **Media** — Cloudflare R2 via ActiveStorage
- **Tests** — RSpec + FactoryBot (backend), Vitest (frontend)
- **Deploy** — Kamal 2 on a Hetzner CAX11 (ARM64, Ubuntu 24.04)

## Prerequisites

- Ruby 3.3 + Bundler (rbenv recommended)
- Node.js 22+ and npm
- Docker (local PostgreSQL runs in a container)

## Quick start

```bash
make dev     # DB + Rails (:3000) + Astro (:4321)
make stop    # stop everything
make status  # show what is running
make test    # backend RSpec + frontend Vitest
make help    # list all commands
```

First-time setup:

```bash
# 1. Local Postgres on :5434 (not 5432 — avoids clashing with other projects)
docker run -d --name ryanriegel-com-db \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=ryanriegel_com_development -p 5434:5432 postgres:16-alpine

# 2. Database password for dev/test (dotenv reads .env)
echo 'DATABASE_PASSWORD=postgres' >> .env

# 3. Backend deps, schema, demo data
bundle install
bin/rails db:create db:migrate db:seed

# 4. Frontend deps
cd frontend && npm install && cp .env.example .env && cd ..

make dev
```

Other frontend scripts (run inside `frontend/`): `npm run dev`, `npm run build`, `npm run check`, `npm test`.

## Tests and CI

`make test` runs everything; individually it is `bundle exec rspec` (backend) and `npm test` in `frontend/`.

CI (`.github/workflows/ci.yml`) gates every PR: Brakeman, `bundler-audit`, RuboCop, RSpec with an undercover coverage gate, `npm audit`, Astro type check/build, and Vitest. `main` is PR-protected with required checks.

## Seed data

`bin/rails db:seed` is idempotent and creates demo content: 5 categories, 14 tags, 25 posts (21 published + 4 drafts), and attaches `cover-01..06.jpg` to six posts when the files exist under `db/seeds/media/`. It also creates a dev-only admin (`admin@example.com` / `admin!!1`) — never in production (`Rails.env.production?` guard).

- `bin/rails db:seed:reseed` — drop, recreate, migrate, seed
- `bin/rails db:seed:destroy` — delete seeded rows (keeps schema; R2 blobs are not deleted)

Media fixtures live in `db/seeds/media/` — see `db/seeds/media/README.md`.

## Admin accounts

There is no self-registration (the API endpoint was removed for production security). Create or remove admins with one-off console commands:

```bash
bin/rails console     # locally — production: kamal app exec -i --reuse "bin/rails console"

User.create!(email: "you@example.com", password: "CHANGE_ME", password_confirmation: "CHANGE_ME")
User.find_by!(email: "old@example.com").destroy!
```

## Project layout

```
app/        Rails API (controllers, models)
config/     database.yml, deploy.yml, deploy-web.yml, storage.yml
db/         migrations, schema.rb, seeds (+ media fixtures)
frontend/   Astro SSR app (pages, components, lib, Dockerfile)
script/     ops scripts: backup.sh + systemd units
spec/       RSpec: factories, model specs, request specs
docs/       operational runbooks (backups)
.github/    CI and deploy workflows
```

## Deployment

Production is one Hetzner CAX11 VPS (ARM64, Ubuntu 24.04) managed by **Kamal 2**:

- `blog-web` — Astro SSR, host-default (owns TLS) — `config/deploy-web.yml`
- `blog-rails` — Rails API on `/api` + `/rails/active_storage` — `config/deploy.yml`
- `postgres` — Kamal accessory, private, named volume
- `kamal-proxy` — Let's Encrypt TLS, host/path routing, zero-downtime rolls

```bash
kamal deploy                            # blog-rails (backend changes)
kamal deploy -c config/deploy-web.yml   # blog-web (frontend changes)
kamal rollback <VERSION>                # roll back one app (versions: kamal app containers)
kamal app logs                          # recent logs (-f to follow)
kamal app details                       # container status/version
```

- Deploy secrets live in `.kamal/secrets` (gitignored). Keys: `KAMAL_REGISTRY_PASSWORD`, `RAILS_MASTER_KEY`, `DATABASE_PASSWORD`, `POSTGRES_PASSWORD` (same value as `DATABASE_PASSWORD`), `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`, `R2_ENDPOINT`.
- Migrations run automatically on boot (`db:prepare` in the container entrypoint; idempotent).
- Media lives in Cloudflare R2 (`config/storage.yml`, ActiveStorage service `:production`) — the box holds no irreplaceable state except Postgres.
- **Nightly backups + restore drill:** see [docs/backups.md](docs/backups.md).

### Automated deploys

`.github/workflows/deploy.yml` deploys on every push to `main` (and manually via *Actions → Deploy → Run workflow*): `blog-rails` first, then `blog-web`. It requires these repository secrets (Settings → Secrets and variables → Actions):

| Secret | Value |
|---|---|
| `DEPLOY_SSH_KEY` | Private key for a CI keypair whose public key is in `/root/.ssh/authorized_keys` on the VPS |
| `KAMAL_REGISTRY_PASSWORD` | GitHub PAT (classic, `write:packages`) used for GHCR |
| `RAILS_MASTER_KEY` | Contents of `config/master.key` |
| `DATABASE_PASSWORD` | Same value as `POSTGRES_PASSWORD` (used for both) |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`, `R2_ENDPOINT` | R2 credentials/endpoint |

Generate the CI keypair with `ssh-keygen -t ed25519 -f ci_deploy -N ""`, append `ci_deploy.pub` to `/root/.ssh/authorized_keys` on the VPS, and paste `ci_deploy` into the `DEPLOY_SSH_KEY` secret.
