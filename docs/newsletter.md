# Email Newsletter

Readers can subscribe by email and get an email whenever a new post is published.
Double opt-in, one-click unsubscribe, delivered via AWS SES SMTP.

## Flows

- **Subscribe** — `/subscribe` page → `POST /api/v1/subscriptions` → `subscribers` row (`pending`) + confirmation email → confirmation link → `GET /api/v1/subscriptions/confirm?token=…` → `confirmed` + redirect to `/subscribe?status=confirmed`.
- **Send** — admin post edit page → "Send to subscribers" (published posts only) → `POST /api/v1/posts/:slug/send_newsletter` → `NewsletterSender` creates one `newsletter_deliveries` row per confirmed subscriber and emails each individually (title, cover, excerpt, link to article).
- **Unsubscribe** — visible footer link → `/subscribe/unsubscribe?token=…` page with a button (POST). Mail clients that support RFC 8058 use the `List-Unsubscribe` / `List-Unsubscribe-Post` headers, which POST directly to `POST /api/v1/subscriptions/unsubscribe?token=…`. There is deliberately **no GET** unsubscribe endpoint (link scanners prefetch GETs).

## Re-sending / failures

Sends are synchronous and audited per recipient in `newsletter_deliveries`:

- Re-clicking "Send to subscribers" is idempotent — already-`sent` rows are skipped.
- `failed` rows (e.g. SES sandbox rejecting an unverified recipient, SMTP outage) are retried on the next click; the admin page reports `sent` / `failed` counts.
- `posts.newsletter_sent_at` is stamped on the first run and never moved.

This means a proxy timeout mid-send is safe: reload the post and click again to continue.

## AWS SES setup (one-time, outside the repo)

The app sends through SES SMTP in `us-east-1` (the same AWS account as the portfolio: `634994702828`).

1. **Production access** — the SES account has been in the sandbox (only verified identities can receive). Request production access in the AWS console (SES → Account dashboard) if still sandboxed. `aws sesv2 get-account --region us-east-1 --query '[ProductionAccessEnabled, SendingEnabled]'` checks it. Until granted, real subscribers get `failed` deliveries with `Email address is not verified` — test sends to your own verified address still work.
2. **Verify the domain** — SES → Verified identities → `ryanriegel.com` (Easy DKIM), then add the 3 DKIM CNAME records in Cloudflare DNS (zone is DNS-only).
3. **SMTP credentials** — IAM → create a user with `ses:SendRawEmail` (or use an existing SES SMTP user), then SES → SMTP settings → Create SMTP credentials (or derive the SMTP password from the secret key). Put the credentials in:
   - `.kamal/secrets` on the deploy box: `SES_SMTP_USERNAME=…`, `SES_SMTP_PASSWORD=…`
   - GitHub repo secrets (Settings → Secrets and variables → Actions): `SES_SMTP_USERNAME`, `SES_SMTP_PASSWORD` (the deploy workflow writes them into `.kamal/secrets`).
   - Blank values are fine until SES is provisioned — the app boots without them (SMTP settings only applied when `SES_SMTP_USERNAME` is present) and sends fail loudly per recipient.
4. **Deploy** — `kamal deploy` (Rails) then `kamal deploy -c config/deploy-web.yml` (Astro: new pages + layout links), or just push to `main` and let CI deploy both.

### Smoke test

1. Visit `https://ryanriegel.com/subscribe`, subscribe with a real address you control.
2. Click the confirm link in the inbox → lands on `/subscribe?status=confirmed`.
3. Open a published post in admin → "Send to subscribers" → confirm the email arrives; check the unsubscribe link works.
4. `kamal app logs` + `rails console` if a delivery shows `failed`:
   `NewsletterDelivery.failed.map { |d| [d.subscriber.email, d.error] }`

## Environment variables

| Variable | Where | Purpose |
|---|---|---|
| `SITE_URL` | `config/deploy.yml` clear (`https://ryanriegel.com`) | Absolute URLs in confirmation/newsletter emails and redirects |
| `SES_SMTP_USERNAME` / `SES_SMTP_PASSWORD` | Kamal secrets | SES SMTP auth. Absent → no `smtp_settings`; sends fail per recipient |
| `SES_SMTP_ADDRESS` | optional env | Default `email-smtp.us-east-1.amazonaws.com` |
| `NEWSLETTER_FROM` | optional env | Default `Ryan Riegel <newsletter@ryanriegel.com>` |
| `ASSET_HOST` | optional env | Optional absolute host override for email cover images (defaults to `SITE_URL`) |

Development writes emails to `tmp/mails/` (`:file` delivery) instead of sending; tests use `:test`.

## Legal footer

CAN-SPAM requires a physical postal address in commercial email footers. The newsletter template currently renders the placeholder `[physical mailing address]` — replace it in `app/views/newsletter_mailer/post_published.{html,text}.erb` with a real address before the first real send.
