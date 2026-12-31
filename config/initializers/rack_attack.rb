# Custom response for throttled requests.
#
# Defined in ALL environments so it can be unit-tested (the throttle rules
# below stay test-disabled).
#
# Rack::Attack 6.x calls the throttled responder with a Rack::Attack::Request
# (a Rack::Request), NOT the raw env hash — match data lives in req.env.
# Rack 3's Rack::Request has no `[]` method, so reading
# env["rack.attack.match_data"] here raised NoMethodError and returned 500
# instead of 429 (found in the first production verification run, 2026-12-24).
Rack::Attack.throttled_responder = lambda do |req|
  match_data = req.env["rack.attack.match_data"] || {}
  period = match_data[:period].to_i
  epoch_time = match_data[:epoch_time]
  retry_after =
    if period.positive? && epoch_time
      period - (epoch_time % period)
    else
      period
    end

  [
    429,
    {
      "Content-Type" => "application/json",
      "Retry-After" => retry_after.to_s
    },
    [ { error: "Rate limit exceeded. Please try again later." }.to_json ]
  ]
end

# Server-side renders call the API from the blog-web container on the Kamal
# network: no X-Forwarded-For, private REMOTE_ADDR. Real browsers always arrive
# through kamal-proxy (forward_headers: true) with X-Forwarded-For set, so a
# request can only look internal when it's a sibling container talking to us.
#
# Why this matters: every public page render fans out to 1-3 /api calls
# (/articles alone hits categories + tags + posts). Without a safelist they all
# key on ONE container IP against the 300-req/5-min `api/ip` bucket — about
# 100 /articles views, or a few seconds of traffic, and every SSR page starts
# rendering "Rate limit exceeded" for the next 5 minutes. Anonymous traffic
# could force that with ~20 requests/sec.
#
# Defined in ALL environments (like the throttled responder above) so it can be
# unit-tested; the safelist itself registers with the throttles below, which
# stay test-disabled.
require "ipaddr"

class Rack::Attack
  INTERNAL_NETWORKS = %w[
    10.0.0.0/8
    172.16.0.0/12
    192.168.0.0/16
    127.0.0.0/8
    ::1
  ].map { |cidr| IPAddr.new(cidr) }.freeze

  def self.internal_request?(req)
    return false if req.env["HTTP_X_FORWARDED_FOR"].present?

    addr = IPAddr.new(req.env["REMOTE_ADDR"].to_s)
    INTERNAL_NETWORKS.any? { |net| net.include?(addr) }
  rescue IPAddr::InvalidAddressError
    false
  end
end

# Only configure Rack::Attack in non-test environments
unless Rails.env.test?
  class Rack::Attack
    # Never rate-limit sibling containers (blog-web's SSR fetches) — they are
    # the site itself, and they all share one IP. See internal_request? above.
    safelist("ssr/internal") do |req|
      Rack::Attack.internal_request?(req)
    end

    # Throttle general API requests by IP
    throttle("api/ip", limit: 300, period: 5.minutes) do |req|
      req.ip if req.path.start_with?("/api")
    end

    # Throttle login attempts by IP
    throttle("login/ip", limit: 5, period: 20.seconds) do |req|
      req.ip if req.path == "/api/v1/login" && req.post?
    end

    # Throttle login attempts by email
    throttle("login/email", limit: 5, period: 20.seconds) do |req|
      if req.path == "/api/v1/login" && req.post?
        req.params.dig("email") || req.params.dig("user", "email")
      end
    end

    # Newsletter subscription signup: cap confirmation-email sends per IP.
    throttle("subscriptions/ip", limit: 5, period: 1.minute) do |req|
      req.ip if req.path == "/api/v1/subscriptions" && req.post?
    end

    # Confirm/unsubscribe token endpoints
    throttle("subscriptions/token/ip", limit: 30, period: 1.minute) do |req|
      req.ip if req.path.start_with?("/api/v1/subscriptions/")
    end

    # Block requests with suspicious user agents
    blocklist("block/bad_agents") do |req|
      # Block requests with no user agent or known bad bots
      req.user_agent.blank? || req.user_agent =~ /sqlmap|nikto|nessus|masscan/i
    end
  end

  Rails.application.config.middleware.use Rack::Attack
end
