require "rails_helper"

RSpec.describe "Api::Posts", type: :request do
  let!(:category) { create(:category, name: "Technology") }
  let!(:tag1) { create(:tag, name: "Ruby") }
  let!(:tag2) { create(:tag, name: "Rails") }
  let!(:published_post) do
    create(:post, :published, title: "Published Post", category: category, tags: [ tag1, tag2 ])
  end
  let!(:draft_post) { create(:post, :draft, title: "Draft Post") }

  describe "GET /api/v1/posts" do
    it "returns only published posts" do
      get "/api/v1/posts"

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)

      expect(json["data"].length).to eq(1)
      expect(json["data"].first["title"]).to eq("Published Post")
    end

    it "includes category and tags" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      post = json["data"].first

      expect(post["category"]).to eq({ "name" => "Technology", "slug" => "technology" })
      expect(post["tags"].length).to eq(2)
      expect(post["tags"].map { |t| t["name"] }).to contain_exactly("Ruby", "Rails")
    end

    it "does not include body in index" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      expect(json["data"].first["body"]).to be_nil
    end

    it "includes pagination metadata" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      expect(json["meta"]).to be_present
      expect(json["meta"]["current_page"]).to eq(1)
      expect(json["meta"]["per_page"]).to eq(20)
      expect(json["meta"]["total_entries"]).to eq(1)
    end
  end

  describe "GET /api/v1/posts?include_body=true" do
    it "includes body for published posts" do
      get "/api/v1/posts", params: { include_body: "true" }

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["data"].first["body"]).to be_present
    end

    it "still excludes draft posts from the public feed" do
      get "/api/v1/posts", params: { include_body: "true" }

      json = JSON.parse(response.body)
      expect(json["data"].map { |p| p["title"] }).not_to include("Draft Post")
    end

    it "returns body nil without the param (default behavior unchanged)" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      expect(json["data"].first["body"]).to be_nil
    end
  end

  describe "cover image serialization" do
    let(:cover_blob) { build_cover_blob(width: 4000, height: 3000) }
    let(:cover_post) do
      post = create(:post, :published, title: "Covered Post")
      post.cover_image.attach(cover_blob)
      post.reload
      post
    end

    before { cover_post }

    it "includes a 4:1 variant URL, content type, byte size, and display dimensions" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      post = json["data"].find { |p| p["title"] == "Covered Post" }

      expect(post["cover_image"]).to include("/rails/active_storage/representations/redirect/")
      expect(post["cover_image_content_type"]).to eq("image/jpeg")
      expect(post["cover_image_byte_size"]).to be_present
      expect(post["cover_image_width"]).to eq(1600)
      expect(post["cover_image_height"]).to eq(400)
    end

    it "keeps admin crop inputs out of list responses" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      post = json["data"].find { |p| p["title"] == "Covered Post" }

      expect(post).not_to have_key("cover_image_source_url")
      expect(post).not_to have_key("cover_crop")
    end

    it "returns nil cover fields for posts without covers" do
      get "/api/v1/posts"

      json = JSON.parse(response.body)
      post = json["data"].find { |p| p["title"] == "Published Post" }

      expect(post["cover_image"]).to be_nil
      expect(post["cover_image_content_type"]).to be_nil
      expect(post["cover_image_byte_size"]).to be_nil
      expect(post["cover_image_width"]).to be_nil
      expect(post["cover_image_height"]).to be_nil
    end

    it "returns the default centre crop and source URL on show for a legacy cover" do
      get "/api/v1/posts/#{cover_post.slug}"

      json = JSON.parse(response.body)
      expect(json["cover_crop"]).to be_nil
      expect(json["cover_image_source_url"]).to include("/rails/active_storage/blobs/redirect/")
      expect(json["cover_image_width"]).to eq(1600)
      expect(json["cover_image_height"]).to eq(400)
    end

    it "returns the stored crop on show" do
      post = create(:post, :published, title: "Cropped Post")
      post.cover_image.attach(cover_blob)
      post.cover_crop_x = 0.25
      post.cover_crop_y = 0.25
      post.cover_crop_w = 0.5
      post.save!

      get "/api/v1/posts/#{post.slug}"

      json = JSON.parse(response.body)
      expect(json["cover_crop"]).to eq({ "x" => 0.25, "y" => 0.25, "w" => 0.5 })
      expect(json["cover_image_width"]).to eq(1600)
      expect(json["cover_image_height"]).to eq(400)
    end

    it "returns nil cover fields for an unanalyzable cover blob" do
      post = create(:post, :published, title: "Broken Cover Post")
      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new("not an image"),
        filename: "broken.png",
        content_type: "image/png"
      )
      post.cover_image.attach(blob)

      get "/api/v1/posts"

      json = JSON.parse(response.body)
      post_json = json["data"].find { |p| p["title"] == "Broken Cover Post" }
      expect(post_json["cover_image"]).to be_nil
      expect(post_json["cover_image_width"]).to be_nil
      expect(post_json["cover_image_height"]).to be_nil
    end
  end

  describe "GET /api/v1/posts/:slug" do
    it "returns the post with body" do
      get "/api/v1/posts/#{published_post.slug}"

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)

      expect(json["title"]).to eq("Published Post")
      expect(json["body"]).to be_present
    end

    it "returns 404 for non-existent post" do
      get "/api/v1/posts/non-existent-slug"

      expect(response).to have_http_status(:not_found)
      json = JSON.parse(response.body)
      expect(json["error"]).to eq("Post not found")
    end

    it "returns 404 for draft posts" do
      get "/api/v1/posts/#{draft_post.slug}"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v1/posts/:slug adjacent navigation" do
    let!(:oldest_post) { create(:post, :published, title: "Oldest Post", published_at: 10.days.ago) }
    let!(:middle_post) { create(:post, :published, title: "Middle Post", published_at: 5.days.ago) }
    let!(:newest_post) { create(:post, :published, title: "Newest Post", published_at: 1.day.ago) }
    let!(:dated_draft) { create(:post, :draft, title: "Dated Draft", published_at: 6.days.ago) }

    it "returns the neighbouring published posts for a middle post" do
      get "/api/v1/posts/#{middle_post.slug}"

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["newer_post"]).to eq({ "title" => "Newest Post", "slug" => newest_post.slug })
      expect(json["older_post"]).to eq({ "title" => "Oldest Post", "slug" => oldest_post.slug })
    end

    it "returns the surrounding posts for the second-newest post" do
      get "/api/v1/posts/#{newest_post.slug}"

      json = JSON.parse(response.body)
      expect(json["newer_post"]).to eq({ "title" => "Published Post", "slug" => published_post.slug })
      expect(json["older_post"]).to eq({ "title" => "Middle Post", "slug" => middle_post.slug })
    end

    it "returns a nil newer_post for the newest post" do
      get "/api/v1/posts/#{published_post.slug}"

      json = JSON.parse(response.body)
      expect(json["newer_post"]).to be_nil
      expect(json["older_post"]).to eq({ "title" => "Newest Post", "slug" => newest_post.slug })
    end

    it "returns a nil older_post for the oldest post" do
      get "/api/v1/posts/#{oldest_post.slug}"

      json = JSON.parse(response.body)
      expect(json["older_post"]).to be_nil
      expect(json["newer_post"]).to eq({ "title" => "Middle Post", "slug" => middle_post.slug })
    end

    it "skips drafts even when they carry a published_at date" do
      get "/api/v1/posts/#{middle_post.slug}"

      json = JSON.parse(response.body)
      expect(json["newer_post"]["title"]).not_to eq("Dated Draft")
      expect(json["older_post"]["title"]).not_to eq("Dated Draft")
    end
  end
end
