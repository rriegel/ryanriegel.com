# Request-spec helpers for the admin auth flows.
#
# POST /api/v1/login no longer returns the JWT in its JSON body — the token is
# delivered only as the signed httpOnly `auth_token` cookie. Specs that want to
# exercise the `Authorization: Bearer` fallback mint a token the same way
# ApplicationController#generate_jwt does.
module AuthHelpers
  def auth_token_for(user)
    secret = ENV["JWT_SECRET_KEY"] || Rails.application.credentials.secret_key_base || Rails.application.secret_key_base
    payload = { sub: user.id, iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
    JWT.encode(payload, secret, "HS256")
  end
end

RSpec.configure do |config|
  config.include AuthHelpers
end
