require "rails_helper"

RSpec.describe "Rack::Attack throttled responder" do
  let(:match_data) { { count: 6, limit: 5, period: 20, epoch_time: 105 } }
  let(:request) { instance_double(Rack::Attack::Request, env: { "rack.attack.match_data" => match_data }) }

  it "returns a 429 JSON response with Retry-After set to the remaining window" do
    status, headers, body = Rack::Attack.configuration.throttled_responder.call(request)

    expect(status).to eq(429)
    expect(headers["Content-Type"]).to eq("application/json")
    expect(headers["Retry-After"]).to eq("15")
    expect(JSON.parse(body.first)).to eq("error" => "Rate limit exceeded. Please try again later.")
  end
end
