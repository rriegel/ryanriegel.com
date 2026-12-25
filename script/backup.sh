#!/usr/bin/env bash
# Nightly Postgres backup -> Cloudflare R2 (ryanriegel.com production).
#
# Runs ON the VPS from a systemd timer (see script/systemd/). Dumps through the
# Kamal postgres accessory container with `docker exec`, so no postgres client
# is needed on the host. Requires the host env file /root/.env.backup (chmod
# 600, root-only — it is NOT in the repo or in .kamal/secrets):
#
#   POSTGRES_PASSWORD         same value the accessory got
#   R2_BACKUP_BUCKET          e.g. ryanriegel-com-backups
#   R2_ACCESS_KEY_ID          R2 API token, Object Read & Write, scoped to
#   R2_SECRET_ACCESS_KEY      the media + backups buckets
#   R2_ENDPOINT               https://<account-id>.r2.cloudflarestorage.com
#
# Fresh install: see "Database backups" in README.md.
#
# Retention: R2 has NO S3-style bucket versioning (PutBucketVersioning is
# unsupported), so every dump is written under its own timestamped key and
# pruning is an R2 dashboard Object lifecycle rule on the backup bucket
# (delete objects N days after upload — 30 days as provisioned). Never
# overwrite a prior dump.
#
# Restore drill: see "Database backups" in README.md. The drill IS the
# control — a backup that has never been restored is a hope, not a backup.
set -euo pipefail

STAMP="$(date -u +%Y-%m-%d_%H%M%SZ)"
DUMP_KEY="pgsql/${STAMP}.sql.gz"

: "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD not set}"
: "${R2_BACKUP_BUCKET:?R2_BACKUP_BUCKET not set}"
: "${R2_ENDPOINT:?R2_ENDPOINT not set}"
: "${R2_ACCESS_KEY_ID:?R2_ACCESS_KEY_ID not set}"
: "${R2_SECRET_ACCESS_KEY:?R2_SECRET_ACCESS_KEY not set}"

# Kamal names accessories <service>-<accessory> — config/deploy.yml has
# service: blog-rails + accessory: postgres => blog-rails-postgres.
# DB name/user come from the accessory's POSTGRES_DB / POSTGRES_USER.
CONTAINER="${POSTGRES_CONTAINER:-blog-rails-postgres}"
DB_USER="${POSTGRES_USER:-ryanriegel}"
DB_NAME="${POSTGRES_DB:-ryanriegel_com_production}"

TMP="$(mktemp /tmp/backup.XXXXXX.sql.gz)"
trap 'rm -f "$TMP"' EXIT

# Dump through the accessory container (pg_dump connects over the local
# socket inside the container; PGPASSWORD is passed through anyway).
docker exec -e PGPASSWORD="$POSTGRES_PASSWORD" "$CONTAINER" \
  pg_dump -U "$DB_USER" -d "$DB_NAME" --no-owner --clean --if-exists \
  | gzip > "$TMP"

# Verify the dump is non-trivial before uploading — a tiny dump means
# something broke; abort rather than store a useless object.
SIZE=$(stat -c%s "$TMP")
if [[ "$SIZE" -lt 1024 ]]; then
  echo "ERROR: dump suspiciously small (${SIZE} bytes) — aborting upload" >&2
  exit 1
fi

# Upload to R2. --region auto is required: R2 ignores it but the AWS CLI
# refuses to sign without some region configured. Checksum calculation is
# pinned to when_required for the same reason as config/storage.yml: newer
# AWS SDKs/CLIs otherwise attach a default CRC32 checksum header to PutObject,
# which S3-compatible stores can reject.
AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID" \
AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY" \
AWS_DEFAULT_REGION=auto \
AWS_REQUEST_CHECKSUM_CALCULATION=when_required \
aws --endpoint-url "$R2_ENDPOINT" --region auto \
  s3 cp "$TMP" "s3://${R2_BACKUP_BUCKET}/${DUMP_KEY}"

echo "$(date -u '+%Y-%m-%d %H:%M:%S UTC') backup ok: ${DUMP_KEY} (${SIZE} bytes)"
