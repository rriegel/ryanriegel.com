class Api::V1::SubscriptionsController < ApplicationController
  # RFC 8058 one-click unsubscribe POSTs arrive as form-encoded bodies from
  # mail clients, not JSON — don't 415 them.
  skip_before_action :validate_content_type, only: [ :unsubscribe ]

  GENERIC_MESSAGE = "Check your inbox to confirm your subscription."

  def create
    email = subscription_email.to_s.strip.downcase
    return render json: { errors: [ "Email is invalid" ] }, status: :unprocessable_entity if email.blank?

    subscriber = Subscriber.find_by(email: email)

    if subscriber.nil?
      subscriber = Subscriber.new(email: email)
      unless subscriber.save
        return render json: { errors: subscriber.errors.full_messages }, status: :unprocessable_entity
      end
      NewsletterMailer.confirm_subscription(subscriber).deliver_now
    elsif subscriber.unsubscribed?
      subscriber.restart!
      NewsletterMailer.confirm_subscription(subscriber).deliver_now
    elsif subscriber.pending?
      NewsletterMailer.confirm_subscription(subscriber).deliver_now
    end
    # Confirmed addresses get the same generic response with no email, so the
    # endpoint never reveals whether an address is already subscribed.

    render json: { message: GENERIC_MESSAGE }, status: :ok
  rescue ActiveRecord::RecordNotUnique
    # Concurrent double-submit: the other request created the row.
    render json: { message: GENERIC_MESSAGE }, status: :ok
  end

  def confirm
    subscriber = Subscriber.find_by(confirmation_token: params[:token]) if params[:token].present?
    if subscriber
      subscriber.confirm!
      redirect_to "#{site_url}/subscribe?status=confirmed", allow_other_host: true
    else
      redirect_to "#{site_url}/subscribe?status=invalid", allow_other_host: true
    end
  end

  def unsubscribe
    subscriber = Subscriber.find_by(unsubscribe_token: params[:token]) if params[:token].present?
    if subscriber
      subscriber.unsubscribe!
      render json: { message: "You have been unsubscribed." }, status: :ok
    else
      render json: { error: "Invalid token" }, status: :not_found
    end
  end

  private

  def subscription_email
    params.dig(:subscription, :email) || params[:email]
  end

  def site_url
    ENV.fetch("SITE_URL", "https://ryanriegel.com").chomp("/")
  end
end
