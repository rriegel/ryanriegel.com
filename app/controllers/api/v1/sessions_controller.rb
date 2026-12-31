class Api::V1::SessionsController < ApplicationController
  before_action :authenticate_user!, only: [ :destroy ]

  def create
    user = User.find_by(email: params.dig(:user, :email))

    if user&.valid_password?(params.dig(:user, :password))
      token = generate_jwt(user)
      set_auth_cookie(token)
      # The JWT is delivered ONLY as the signed httpOnly cookie above. It is
      # deliberately not echoed in the JSON body: a readable copy would let any
      # XSS on the origin lift the token straight out of the response, which is
      # exactly what the HttpOnly flag exists to prevent.
      render json: {
        status: { code: 200, message: "Logged in successfully." },
        data: { user: user_json(user) }
      }, status: :ok
    else
      render json: {
        status: { code: 401, message: "Invalid email or password." }
      }, status: :unauthorized
    end
  end

  def destroy
    if current_user
      clear_auth_cookie
      render json: {
        status: { code: 200, message: "Logged out successfully." }
      }, status: :ok
    else
      render json: {
        status: { code: 401, message: "Couldn't find an active session." }
      }, status: :unauthorized
    end
  end

  private

  def set_auth_cookie(token)
    is_secure = ENV.fetch("COOKIE_SECURE", Rails.env.production?).to_s == "true"
    Rails.logger.info "[AUTH] secret_key_base present: #{Rails.application.secret_key_base.present?}"
    Rails.logger.info "[AUTH] Setting auth_token cookie: secure=#{is_secure}, httponly=true, same_site=lax, path=/"
    cookies.signed[:auth_token] = {
      value: token,
      httponly: true,
      secure: is_secure,
      same_site: :lax,
      expires: 24.hours.from_now
    }
    Rails.logger.info "[AUTH] Cookie jar after set: #{cookies[:auth_token].present?}"
  end

  def clear_auth_cookie
    cookies.delete(:auth_token)
  end
end
