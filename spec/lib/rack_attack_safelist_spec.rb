require "rails_helper"

# The `ssr/internal` safelist keeps blog-web's server-side API fetches out of
# the per-IP throttles: they all share one container IP, so without it a
# hundred /articles views would drain the 300-req/5-min `api/ip` bucket and
# every SSR page would render a 429 for the rest of the window.
RSpec.describe "Rack::Attack internal (SSR) safelist" do
  def internal?(env)
    Rack::Attack.internal_request?(Rack::Attack::Request.new(Rack::MockRequest.env_for("/api/v1/posts", env)))
  end

  it "matches sibling-container fetches: private REMOTE_ADDR, no X-Forwarded-For" do
    expect(internal?("REMOTE_ADDR" => "172.18.0.5")).to be(true)
    expect(internal?("REMOTE_ADDR" => "10.0.0.12")).to be(true)
    expect(internal?("REMOTE_ADDR" => "192.168.1.20")).to be(true)
    expect(internal?("REMOTE_ADDR" => "127.0.0.1")).to be(true)
    expect(internal?("REMOTE_ADDR" => "::1")).to be(true)
  end

  it "does not match a public client, even when the proxy's own address is private" do
    expect(internal?("REMOTE_ADDR" => "203.0.113.9")).to be(false)
    # kamal-proxy connects from the docker network but forwards the real client IP
    expect(
      internal?("REMOTE_ADDR" => "172.18.0.5", "HTTP_X_FORWARDED_FOR" => "203.0.113.9")
    ).to be(false)
  end

  it "does not match when REMOTE_ADDR is missing or unparseable" do
    expect(internal?("REMOTE_ADDR" => "not-an-ip")).to be(false)
    expect(internal?("REMOTE_ADDR" => "")).to be(false)
  end
end
