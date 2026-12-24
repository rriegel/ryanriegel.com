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

# Only configure Rack::Attack in non-test environments
unless Rails.env.test?
  class Rack::Attack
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

    # Block requests with suspicious user agents
    blocklist("block/bad_agents") do |req|
      # Block requests with no user agent or known bad bots
      req.user_agent.blank? || req.user_agent =~ /sqlmap|nikto|nessus|masscan/i
    end
  end

  Rails.application.config.middleware.use Rack::Attack
end
