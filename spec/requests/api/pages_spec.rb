require "rails_helper"

RSpec.describe "API::Pages", type: :request do
  let!(:page_record) { create(:page, slug: "about", title: "About", body: "<p>Hello</p>") }
  let(:user) { create(:user, password: "password123", password_confirmation: "password123") }

  def login_and_get_token
    post "/api/v1/login", params: { user: { email: user.email, password: "password123" } }, as: :json
    response.parsed_body.dig("data", "token")
  end

  def auth_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end

  describe "GET /api/v1/pages/:slug" do
    it "returns the page without authentication" do
      get "/api/v1/pages/about"

      expect(response).to have_http_status(:ok)
      json = response.parsed_body
      expect(json["slug"]).to eq("about")
      expect(json["title"]).to eq("About")
      expect(json["body"]).to eq("<p>Hello</p>")
      expect(json["lock_version"]).to eq(0)
    end

    it "returns 404 for a missing slug" do
      get "/api/v1/pages/nope"

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body["error"]).to eq("Page not found")
    end
  end

  describe "PATCH /api/v1/pages/:slug" do
    it "returns 401 when not authenticated" do
      patch "/api/v1/pages/about", params: { page: { title: "Hacked", body: "<p>no</p>" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(page_record.reload.title).to eq("About")
    end

    it "updates title and body when authenticated" do
      token = login_and_get_token
      patch "/api/v1/pages/about",
            params: { page: { title: "About Me", body: "<p>Updated</p>", lock_version: 0 } },
            headers: auth_headers(token), as: :json

      expect(response).to have_http_status(:ok)
      json = response.parsed_body
      expect(json["title"]).to eq("About Me")
      expect(json["body"]).to eq("<p>Updated</p>")
      expect(json["lock_version"]).to eq(1)

      page_record.reload
      expect(page_record.title).to eq("About Me")
      expect(page_record.body).to eq("<p>Updated</p>")
    end

    it "sanitizes the body on update" do
      token = login_and_get_token
      patch "/api/v1/pages/about",
            params: { page: { body: '<p>ok</p><script>alert(1)</script><a href="javascript:alert(1)">x</a>' } },
            headers: auth_headers(token), as: :json

      expect(response).to have_http_status(:ok)
      expect(page_record.reload.body).not_to include("<script")
      expect(page_record.body).not_to include("javascript:")
    end

    it "returns 409 when lock_version is stale" do
      token = login_and_get_token
      page_record.update!(title: "Someone Else")

      patch "/api/v1/pages/about",
            params: { page: { title: "Mine", body: "<p>x</p>", lock_version: 0 } },
            headers: auth_headers(token), as: :json

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body["error"]).to be_present
      expect(page_record.reload.title).to eq("Someone Else")
    end

    it "returns 409 when the row changes between load and save (StaleObjectError)" do
      token = login_and_get_token
      # Simulate a concurrent write landing after the before_action loaded the
      # record: the controller holds an instance at lock_version 0 while the DB
      # row is already at 1, so @page.update raises StaleObjectError even
      # though the client's posted lock_version matches the DB row.
      stale_page = Page.find_by!(slug: "about")
      Page.where(id: stale_page.id).update_all(title: "Concurrent", lock_version: 1)
      allow(Page).to receive(:find_by!).with(slug: "about").and_return(stale_page)

      patch "/api/v1/pages/about",
            params: { page: { title: "Mine", body: "<p>x</p>", lock_version: 1 } },
            headers: auth_headers(token), as: :json

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body["error"]).to eq("This page has been modified in another tab. Please reload and try again.")
      expect(page_record.reload.title).to eq("Concurrent")
    end

    it "returns 422 for a blank body" do
      token = login_and_get_token
      patch "/api/v1/pages/about",
            params: { page: { title: "About", body: "" } },
            headers: auth_headers(token), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to be_present
    end

    it "returns 404 for a missing slug" do
      token = login_and_get_token
      patch "/api/v1/pages/nope",
            params: { page: { title: "X", body: "<p>x</p>" } },
            headers: auth_headers(token), as: :json

      expect(response).to have_http_status(:not_found)
    end
  end
end
