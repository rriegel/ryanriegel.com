require "rails_helper"

RSpec.describe "API::Subscriptions", type: :request do
  before { ActionMailer::Base.deliveries.clear }

  describe "POST /api/v1/subscriptions" do
    it "creates a pending subscriber and sends a confirmation email" do
      expect {
        post "/api/v1/subscriptions", params: { subscription: { email: "Reader@Example.com" } }, as: :json
      }.to change(Subscriber, :count).by(1)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["message"]).to eq("Check your inbox to confirm your subscription.")

      subscriber = Subscriber.last
      expect(subscriber.email).to eq("reader@example.com")
      expect(subscriber).to be_pending
      expect(ActionMailer::Base.deliveries.length).to eq(1)
      expect(ActionMailer::Base.deliveries.last.to).to eq([ "reader@example.com" ])
    end

    it "accepts a bare email param" do
      expect {
        post "/api/v1/subscriptions", params: { email: "bare@example.com" }, as: :json
      }.to change(Subscriber, :count).by(1)

      expect(response).to have_http_status(:ok)
    end

    it "returns 422 for an invalid email and sends nothing" do
      expect {
        post "/api/v1/subscriptions", params: { subscription: { email: "not-an-email" } }, as: :json
      }.not_to change(Subscriber, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("Email is invalid")
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "returns 422 when the email is blank" do
      post "/api/v1/subscriptions", params: { subscription: { email: "" } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "resends the confirmation for an existing pending subscriber without duplicating the row" do
      subscriber = create(:subscriber)

      expect {
        post "/api/v1/subscriptions", params: { subscription: { email: subscriber.email } }, as: :json
      }.not_to change(Subscriber, :count)

      expect(response).to have_http_status(:ok)
      expect(ActionMailer::Base.deliveries.length).to eq(1)
      expect(ActionMailer::Base.deliveries.last.text_part.body.to_s).to include(subscriber.confirmation_token)
    end

    it "returns the same generic response for a confirmed subscriber and sends no email" do
      subscriber = create(:subscriber, :confirmed)

      expect {
        post "/api/v1/subscriptions", params: { subscription: { email: subscriber.email } }, as: :json
      }.not_to change(Subscriber, :count)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["message"]).to eq("Check your inbox to confirm your subscription.")
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "restarts an unsubscribed subscriber with fresh tokens and sends a confirmation" do
      subscriber = create(:subscriber, :unsubscribed)
      old_confirmation_token = subscriber.confirmation_token

      post "/api/v1/subscriptions", params: { subscription: { email: subscriber.email } }, as: :json

      expect(response).to have_http_status(:ok)
      subscriber.reload
      expect(subscriber).to be_pending
      expect(subscriber.confirmation_token).not_to eq(old_confirmation_token)
      expect(ActionMailer::Base.deliveries.length).to eq(1)
    end
  end

  describe "GET /api/v1/subscriptions/confirm" do
    it "confirms the subscriber and redirects to the subscribe page" do
      subscriber = create(:subscriber)

      get "/api/v1/subscriptions/confirm", params: { token: subscriber.confirmation_token }

      expect(response).to redirect_to("https://ryanriegel.com/subscribe?status=confirmed")
      expect(subscriber.reload).to be_confirmed
    end

    it "redirects with status=invalid for an unknown token" do
      get "/api/v1/subscriptions/confirm", params: { token: "bogus" }

      expect(response).to redirect_to("https://ryanriegel.com/subscribe?status=invalid")
    end

    it "redirects with status=invalid when the token is missing" do
      get "/api/v1/subscriptions/confirm"

      expect(response).to redirect_to("https://ryanriegel.com/subscribe?status=invalid")
    end

    it "is idempotent" do
      subscriber = create(:subscriber, :confirmed, confirmed_at: 1.day.ago)
      original = subscriber.confirmed_at

      get "/api/v1/subscriptions/confirm", params: { token: subscriber.confirmation_token }

      expect(response).to redirect_to("https://ryanriegel.com/subscribe?status=confirmed")
      expect(subscriber.reload.confirmed_at).to eq(original)
    end
  end

  describe "POST /api/v1/subscriptions/unsubscribe" do
    it "unsubscribes a subscriber with a valid token" do
      subscriber = create(:subscriber, :confirmed)

      post "/api/v1/subscriptions/unsubscribe", params: { token: subscriber.unsubscribe_token }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["message"]).to eq("You have been unsubscribed.")
      expect(subscriber.reload).to be_unsubscribed
    end

    it "returns 404 for an unknown token" do
      post "/api/v1/subscriptions/unsubscribe", params: { token: "bogus" }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body["error"]).to eq("Invalid token")
    end

    it "returns 404 when the token is missing" do
      post "/api/v1/subscriptions/unsubscribe", as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "accepts a form-encoded RFC 8058 one-click POST" do
      subscriber = create(:subscriber, :confirmed)

      post "/api/v1/subscriptions/unsubscribe?token=#{subscriber.unsubscribe_token}",
           params: "List-Unsubscribe=One-Click",
           headers: { "CONTENT_TYPE" => "application/x-www-form-urlencoded" }

      expect(response).to have_http_status(:ok)
      expect(subscriber.reload).to be_unsubscribed
    end
  end

  it "does not allow GET to unsubscribe" do
    subscriber = create(:subscriber, :confirmed)

    get "/api/v1/subscriptions/unsubscribe", params: { token: subscriber.unsubscribe_token }

    expect(response).to have_http_status(:not_found)
    expect(subscriber.reload).to be_confirmed
  end
end
