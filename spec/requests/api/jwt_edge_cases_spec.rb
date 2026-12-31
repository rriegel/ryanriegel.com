require "rails_helper"

RSpec.describe "JWT Authentication Edge Cases", type: :request do
  let(:user) { create(:user) }
  let(:jwt_secret) do
    ENV["JWT_SECRET_KEY"] || Rails.application.credentials.secret_key_base || Rails.application.secret_key_base
  end
  let(:valid_token) do
    payload = { sub: user.id, iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
    JWT.encode(payload, jwt_secret, "HS256")
  end

  describe "expired JWT token" do
    let(:expired_token) do
      payload = { sub: user.id, iat: 2.days.ago.to_i, exp: 1.day.ago.to_i }
      JWT.encode(payload, jwt_secret, "HS256")
    end

    it "returns 401 for expired token on protected endpoint" do
      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer #{expired_token}" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 for expired token on write operation" do
      put "/api/v1/posts/test-slug",
          params: { post: { title: "Updated" } },
          headers: { "Authorization" => "Bearer #{expired_token}" },
          as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "malformed Authorization header" do
    it "returns 401 when header has no Bearer prefix" do
      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => valid_token },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 when header is empty string" do
      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 when header has invalid format" do
      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "InvalidFormat" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 when token is garbage" do
      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer not.a.valid.jwt.token" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 when token has wrong signature" do
      payload = { sub: user.id, iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
      wrong_secret = "wrong_secret_key"
      tampered_token = JWT.encode(payload, wrong_secret, "HS256")

      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer #{tampered_token}" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "valid JWT for deleted user" do
    let(:deleted_user_token) do
      deleted_user = create(:user)
      payload = { sub: deleted_user.id, iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
      token = JWT.encode(payload, jwt_secret, "HS256")
      deleted_user.destroy
      token
    end

    it "returns 401 when user no longer exists" do
      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer #{deleted_user_token}" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 for write operation when user no longer exists" do
      put "/api/v1/posts/test-slug",
          params: { post: { title: "Updated" } },
          headers: { "Authorization" => "Bearer #{deleted_user_token}" },
          as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "JWT with missing or invalid payload" do
    it "returns 401 when token has no sub claim" do
      payload = { iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
      token = JWT.encode(payload, jwt_secret, "HS256")

      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer #{token}" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 when sub is non-existent user ID" do
      payload = { sub: 999_999, iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
      token = JWT.encode(payload, jwt_secret, "HS256")

      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer #{token}" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 when sub is nil" do
      payload = { sub: nil, iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
      token = JWT.encode(payload, jwt_secret, "HS256")

      post "/api/v1/posts",
           params: { post: { title: "Test", body: "Body", status: "draft" } },
           headers: { "Authorization" => "Bearer #{token}" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "optional authentication on public read endpoints" do
    let(:garbage_token) { "not.a.valid.jwt.token" }

    it "treats an unreadable Bearer token as anonymous on GET /api/v1/posts" do
      published = create(:post, :published)
      create(:post, :draft)

      get "/api/v1/posts", headers: { "Authorization" => "Bearer #{garbage_token}" }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["data"].map { |post| post["slug"] }).to eq([ published.slug ])
    end

    it "treats a token without a sub claim as anonymous on GET /api/v1/posts" do
      payload = { iat: Time.current.to_i, exp: 24.hours.from_now.to_i }
      token = JWT.encode(payload, jwt_secret, "HS256")

      get "/api/v1/posts", headers: { "Authorization" => "Bearer #{token}" }

      expect(response).to have_http_status(:ok)
    end

    it "keeps drafts hidden from a caller whose Bearer token is invalid" do
      draft = create(:post, :draft)

      get "/api/v1/posts/#{draft.slug}", headers: { "Authorization" => "Bearer #{garbage_token}" }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "public endpoints remain accessible" do
    it "allows GET /api/v1/posts without authentication" do
      get "/api/v1/posts"

      expect(response).to have_http_status(:ok)
    end

    it "allows GET /api/v1/categories without authentication" do
      get "/api/v1/categories"

      expect(response).to have_http_status(:ok)
    end

    it "allows GET /api/v1/tags without authentication" do
      get "/api/v1/tags"

      expect(response).to have_http_status(:ok)
    end
  end
end
