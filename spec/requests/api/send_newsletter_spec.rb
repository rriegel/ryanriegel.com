require "rails_helper"

RSpec.describe "API::Posts#send_newsletter", type: :request do
  let(:user) { create(:user, password: "password123", password_confirmation: "password123") }
  let(:post_record) { create(:post, :published, title: "Newsletter Post") }

  before { ActionMailer::Base.deliveries.clear }

  def auth_headers
    { "Authorization" => "Bearer #{auth_token_for(user)}" }
  end

  it "returns 401 when unauthenticated" do
    post "/api/v1/posts/#{post_record.slug}/send_newsletter", as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(ActionMailer::Base.deliveries).to be_empty
    expect(post_record.reload.newsletter_sent_at).to be_nil
  end

  it "returns 404 for an unknown slug" do
    post "/api/v1/posts/nope/send_newsletter", headers: auth_headers, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it "returns 422 for a draft post" do
    draft = create(:post, :draft)

    post "/api/v1/posts/#{draft.slug}/send_newsletter", headers: auth_headers, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["error"]).to eq("Post must be published before sending.")
  end

  it "emails every confirmed subscriber and reports counts" do
    confirmed = create(:subscriber, :confirmed)
    create(:subscriber, :pending)
    create(:subscriber, :unsubscribed)

    post "/api/v1/posts/#{post_record.slug}/send_newsletter", headers: auth_headers, as: :json

    expect(response).to have_http_status(:ok)
    json = response.parsed_body
    expect(json["sent"]).to eq(1)
    expect(json["failed"]).to eq(0)
    expect(json["remaining"]).to eq(0)
    expect(json["subscriber_count"]).to eq(1)
    expect(ActionMailer::Base.deliveries.length).to eq(1)
    expect(ActionMailer::Base.deliveries.first.to).to eq([ confirmed.email ])
    expect(post_record.reload.newsletter_sent_at).to be_present
  end

  it "is idempotent on repeat sends" do
    create(:subscriber, :confirmed)
    post "/api/v1/posts/#{post_record.slug}/send_newsletter", headers: auth_headers, as: :json
    ActionMailer::Base.deliveries.clear

    post "/api/v1/posts/#{post_record.slug}/send_newsletter", headers: auth_headers, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["sent"]).to eq(0)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "exposes newsletter_sent_at on the post payload" do
    get "/api/v1/posts/#{post_record.slug}"
    expect(response.parsed_body["newsletter_sent_at"]).to be_nil

    post "/api/v1/posts/#{post_record.slug}/send_newsletter", headers: auth_headers, as: :json
    get "/api/v1/posts/#{post_record.slug}"

    expect(response.parsed_body["newsletter_sent_at"]).to be_present
  end
end
