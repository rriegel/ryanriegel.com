require "rails_helper"

# Regression guard: the Astro dev origin (http://localhost:4321) must not be a
# trusted credentialed origin outside development. CI runs in test env, which is
# non-development like production — if the `if Rails.env.development?` gate in
# config/initializers/cors.rb is ever dropped, these headers come back.
RSpec.describe "CORS", type: :request do
  it "does not grant the dev Astro origin credentialed cross-origin access" do
    options "/api/v1/posts", headers: {
      "Origin" => "http://localhost:4321",
      "Access-Control-Request-Method" => "POST"
    }

    expect(response.headers["Access-Control-Allow-Origin"]).to be_nil
    expect(response.headers["Access-Control-Allow-Credentials"]).to be_nil
  end
end
