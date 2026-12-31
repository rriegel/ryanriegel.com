# Shared JWT admin auth: signed `auth_token` cookie first, `Authorization:
# Bearer` fallback. Extracted so controllers that do NOT inherit from
# ApplicationController (e.g. DirectUploadsController, which must stay under
# ActiveStorage::BaseController to reuse the engine's upload JSON) still run
# the exact same check.
module JwtAuthentication
  extend ActiveSupport::Concern

  protected

  def authenticate_user!
    token = extract_token
    if token
      decoded = decode_jwt(token)
      if decoded && decoded[:user_id]
        @current_user = User.find_by(id: decoded[:user_id])
      end
    end

    unless @current_user
      render json: { error: "Not authenticated" }, status: :unauthorized
    end
  end

  def optional_authenticate_user!
    token = extract_token
    return unless token

    decoded = decode_jwt(token)
    if decoded && decoded[:user_id]
      @current_user = User.find_by(id: decoded[:user_id])
    end
  end

  def current_user
    @current_user
  end

  private

  def extract_token
    # Try cookie first, then fall back to Authorization header for backwards compatibility
    token = cookies.signed[:auth_token]
    return token if token.present?

    header = request.headers["Authorization"]
    return nil unless header&.start_with?("Bearer ")

    header.split(" ", 2).last
  end

  def decode_jwt(token)
    secret = ENV["JWT_SECRET_KEY"] || Rails.application.credentials.secret_key_base || Rails.application.secret_key_base
    decoded = JWT.decode(token, secret, true, algorithm: "HS256")
    { user_id: decoded[0]["sub"] }
  rescue JWT::DecodeError, JWT::ExpiredSignature
    nil
  end
end
