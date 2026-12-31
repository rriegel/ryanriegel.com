require "rails_helper"

# Regression guard: the ActiveStorage engine's POST /rails/active_storage/direct_uploads
# is anonymous by default, and its controller inherits ActionController::Base
# (not ApplicationController), so app auth never ran. Anonymous callers could
# mint presigned upload URLs for the media bucket.
RSpec.describe "ActiveStorage direct uploads", type: :request do
  let(:user) { create(:user) }
  let(:content) { "fake image bytes" }
  let(:blob_params) do
    {
      blob: {
        filename: "photo.png",
        byte_size: content.bytesize,
        checksum: Base64.strict_encode64(Digest::MD5.digest(content)),
        content_type: "image/png"
      }
    }
  end

  def sign_in_via_login
    post "/api/v1/login",
      params: { user: { email: user.email, password: "password123" } },
      as: :json
    response.parsed_body.dig("data", "token")
  end

  describe "POST /rails/active_storage/direct_uploads" do
    it "rejects anonymous requests without creating a blob" do
      expect {
        post "/rails/active_storage/direct_uploads", params: blob_params, as: :json
      }.not_to change(ActiveStorage::Blob, :count)

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body["error"]).to eq("Not authenticated")
    end

    it "rejects an invalid Bearer token" do
      expect {
        post "/rails/active_storage/direct_uploads",
          params: blob_params,
          headers: { "Authorization" => "Bearer not-a-real-token" },
          as: :json
      }.not_to change(ActiveStorage::Blob, :count)

      expect(response).to have_http_status(:unauthorized)
    end

    it "accepts a signed-in admin via the auth cookie the browser XHR sends" do
      sign_in_via_login

      expect {
        post "/rails/active_storage/direct_uploads", params: blob_params, as: :json
      }.to change(ActiveStorage::Blob, :count).by(1)

      expect(response).to have_http_status(:ok)
      direct_upload = response.parsed_body["direct_upload"]
      expect(direct_upload["url"]).to be_present
      # Test env uses the Disk service (headers = Content-Type only); the S3
      # service used in production also adds Content-MD5 + Content-Disposition.
      expect(direct_upload["headers"]).to include("Content-Type" => "image/png")
      expect(response.parsed_body["signed_id"]).to be_present
    end

    it "accepts a signed-in admin via Bearer token" do
      token = sign_in_via_login

      expect {
        post "/rails/active_storage/direct_uploads",
          params: blob_params,
          headers: { "Authorization" => "Bearer #{token}" },
          as: :json
      }.to change(ActiveStorage::Blob, :count).by(1)

      expect(response).to have_http_status(:ok)
    end
  end
end
