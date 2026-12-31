require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # ActiveStorage: production media lives in Cloudflare R2 via the
  # S3-compatible "production" service in config/storage.yml. NOT :local —
  # the container filesystem is ephemeral (uploads written there vanish on
  # every deploy, and blob redirects then 404). Found live 2026-12-24: a
  # `:local` default here had production serving /rails/active_storage/disk
  # URLs for seeded covers that no longer existed.
  config.active_storage.service = :production

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  # Required alongside force_ssl in the SWAG deployment: the Astro container's
  # SSR fetches hit Rails over plain HTTP inside the Docker network — assume_ssl
  # treats them as SSL so force_ssl doesn't 301-redirect them (nothing listens
  # on TLS container-to-container). Real traffic arrives https via SWAG.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  # Enabled for the SWAG deployment: TLS terminates at nginx, which passes
  # X-Forwarded-Proto=https, so request.ssl? is true and Secure cookies work.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # config.cache_store = :mem_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  # config.active_job.queue_adapter = :resque

  # Email delivery: newsletter + subscription confirmation via AWS SES SMTP.
  # SES_SMTP_USERNAME/PASSWORD come from Kamal secrets; if they are absent
  # (e.g. before SES is provisioned) boot still succeeds and sends fail
  # loudly, which NewsletterSender records per-recipient.
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.raise_delivery_errors = true
  config.action_mailer.default_url_options = { host: ENV.fetch("SITE_URL", "https://ryanriegel.com") }
  if ENV["SES_SMTP_USERNAME"].present?
    config.action_mailer.smtp_settings = {
      address: ENV.fetch("SES_SMTP_ADDRESS", "email-smtp.us-east-1.amazonaws.com"),
      port: 587,
      user_name: ENV["SES_SMTP_USERNAME"],
      password: ENV["SES_SMTP_PASSWORD"],
      authentication: :plain,
      enable_starttls_auto: true
    }
  end

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
