require "rails_helper"

RSpec.describe "Authentication", type: :request do
  let(:user) { create(:user, password: "password123", password_confirmation: "password123") }

  describe "POST /api/v1/register" do
    it "returns 404 — self-registration removed for deployment (admins created via console)" do
      post "/api/v1/register",
        params: { user: { email: "newuser@example.com", password: "password123", password_confirmation: "password123" } },
        as: :json

      expect(response).to have_http_status(:not_found)
      expect(User.where(email: "newuser@example.com")).not_to exist
    end
  end

  describe "POST /api/v1/login" do
    before { user }

    it "sets auth cookie for valid credentials" do
      post "/api/v1/login", params: { user: { email: user.email, password: "password123" } }, as: :json

      expect(response).to have_http_status(:ok)
      # JWT is delivered only via the signed httpOnly cookie, not the body.
      expect(response.parsed_body["data"]).not_to have_key("token")
      expect(response.cookies["auth_token"]).to be_present
      expect(response.parsed_body["data"]["user"]["email"]).to eq(user.email)
    end

    it "returns 401 for invalid credentials" do
      post "/api/v1/login", params: { user: { email: user.email, password: "wrong" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body["status"]["code"]).to eq(401)
    end
  end

  describe "DELETE /api/v1/logout" do
    before { user }

    it "logs out successfully" do
      post "/api/v1/login", params: { user: { email: user.email, password: "password123" } }, as: :json
      delete "/api/v1/logout", as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["status"]["message"]).to eq("Logged out successfully.")
    end
  end
end
