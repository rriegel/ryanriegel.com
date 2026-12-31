class ApplicationController < ActionController::API
  include Devise::Controllers::Helpers
  include ActionController::MimeResponds
  include ActionController::Cookies
  include JwtAuthentication
  before_action :configure_permitted_parameters, if: :devise_controller?
  before_action :validate_content_type, if: -> { request.post? || request.put? || request.patch? }

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :email, :password, :password_confirmation ])
    devise_parameter_sanitizer.permit(:sign_in, keys: [ :email, :password ])
  end

  def validate_content_type
    content_type = request.content_type
    return if content_type.blank?
    return if content_type.include?("application/json")

    render json: { error: "Content-Type must be application/json" }, status: :unsupported_media_type
  end

  private

  def generate_jwt(user)
    payload = {
      sub: user.id,
      iat: Time.now.to_i,
      exp: 24.hours.from_now.to_i
    }
    secret = ENV["JWT_SECRET_KEY"] || Rails.application.credentials.secret_key_base || Rails.application.secret_key_base
    JWT.encode(payload, secret, "HS256")
  end

  def user_json(user)
    {
      id: user.id,
      email: user.email,
      created_at: user.created_at,
      updated_at: user.updated_at
    }
  end
end
