# Database backups

Nightly `pg_dump` of the production Postgres accessory → Cloudflare R2 backup
bucket, run by a systemd timer on the VPS (`script/backup.sh` +
`script/systemd/`).

- **Retention:** R2 has no S3-style bucket versioning (`PutBucketVersioning` is
  unsupported), so every dump is written under its own timestamped key
  (`pgsql/<UTC timestamp>.sql.gz`, never overwritten) and an age-based **R2
  Object lifecycle rule** on the backup bucket prunes old objects (30 days).
  Nothing in the script deletes objects. Optionally add a bucket-lock policy for
  a hard undeletable window.
- **The restore drill is the control** — a backup that has never been restored
  is not a backup. Run the drill weekly (or at least after touching backups).

## One-time box setup (as root on the VPS)

```bash
# 1. AWS CLI v2 (S3 client for R2) + the script. Ubuntu 24.04 (noble) has NO
#    awscli apt package — install the official v2 bundle (arm64 build).
apt-get update && apt-get install -y unzip
curl -sS https://awscli.amazonaws.com/awscli-exe-linux-aarch64.zip -o /tmp/awscli.zip
unzip -q /tmp/awscli.zip -d /tmp && /tmp/aws/install
rm -rf /tmp/aws /tmp/awscli.zip && aws --version   # /usr/local/bin/aws
install -m 700 script/backup.sh /usr/local/bin/ryanriegel-backup.sh

# 2. Backup env file (root-only, NOT in the repo or .kamal/secrets).
#    The R2 token must cover BOTH buckets (media + backups), Object Read & Write.
cat > /root/.env.backup <<'EOF'
POSTGRES_PASSWORD=...
R2_BACKUP_BUCKET=ryanriegel-com-backups
R2_ACCESS_KEY_ID=...
R2_SECRET_ACCESS_KEY=...
R2_ENDPOINT=https://<account-id>.r2.cloudflarestorage.com
EOF
chmod 600 /root/.env.backup

# 3. systemd units (timer fires daily at 03:15 UTC, Persistent=true)
install -m 644 script/systemd/ryanriegel-backup.service /etc/systemd/system/
install -m 644 script/systemd/ryanriegel-backup.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now ryanriegel-backup.timer
systemctl list-timers 'ryanriegel-backup*' --no-pager

# 4. First run + proof it landed
systemctl start ryanriegel-backup.service
journalctl -u ryanriegel-backup.service -n 20 --no-pager   # -> "backup ok: pgsql/<stamp>.sql.gz (... bytes)"
```

Check the bucket contents and the lifecycle rule in the R2 dashboard
(`ryanriegel-com-backups` → Object lifecycle rules).

## Restore drill

Pull the latest dump, load it into a scratch Postgres container, and verify the
data is really there:

```bash
set -a; . /root/.env.backup; set +a          # R2_* / POSTGRES_PASSWORD vars
# the AWS CLI reads AWS_* names, not R2_* — map them for interactive use
# (script/backup.sh does this itself when it uploads)
export AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID" \
       AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY" \
       AWS_DEFAULT_REGION=auto

LATEST=$(aws --endpoint-url "$R2_ENDPOINT" --region auto \
  s3 ls "s3://$R2_BACKUP_BUCKET/pgsql/" | sort | tail -1 | awk '{print $4}')
echo "$LATEST"

aws --endpoint-url "$R2_ENDPOINT" --region auto \
  s3 cp "s3://$R2_BACKUP_BUCKET/pgsql/$LATEST" /tmp/restore.sql.gz

docker run -d --name pg-restore -e POSTGRES_PASSWORD=scratch postgres:16-alpine
until docker exec pg-restore pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done
docker exec pg-restore createdb -U postgres ryanriegel_com_production
gunzip -c /tmp/restore.sql.gz | \
  docker exec -i pg-restore psql -U postgres -q -d ryanriegel_com_production

# Pass: posts = 25 (21 published + 4 drafts), blob rows present, titles intact.
docker exec pg-restore psql -U postgres -d ryanriegel_com_production \
  -c 'SELECT count(*) FROM posts;' \
  -c 'SELECT count(*) FROM active_storage_blobs;' \
  -c 'SELECT title FROM posts ORDER BY id LIMIT 3;'

docker rm -f pg-restore && rm -f /tmp/restore.sql.gz
```

## Verifying the schedule is alive

```bash
systemctl list-timers 'ryanriegel-backup*' --no-pager   # LAST / NEXT columns
systemctl status ryanriegel-backup.service --no-pager   # last result
journalctl -u ryanriegel-backup.service -n 30 --no-pager
```
