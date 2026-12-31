require "rails_helper"

RSpec.describe Post, type: :model do
  describe "associations" do
    it { should belong_to(:category).optional }
    it { should have_many(:post_tags).dependent(:destroy) }
    it { should have_many(:tags).through(:post_tags) }
  end

  describe "validations" do
    subject { build(:post) }

    it { should validate_presence_of(:title) }
    it { should validate_uniqueness_of(:title) }
    it { should validate_presence_of(:body) }
    it { should validate_presence_of(:status) }
  end

  describe "enums" do
    it { should define_enum_for(:status).with_values(draft: 0, published: 1) }
  end

  describe "scopes" do
    let!(:published_post) { create(:post, :published) }
    let!(:draft_post) { create(:post, status: :draft) }

    it "returns only published posts" do
      expect(Post.published).to include(published_post)
      expect(Post.published).not_to include(draft_post)
    end

    it "returns only draft posts" do
      expect(Post.drafts).to include(draft_post)
      expect(Post.drafts).not_to include(published_post)
    end
  end

  describe "slug generation" do
    it "auto-generates slug from title" do
      post = create(:post, title: "My Awesome Post")
      expect(post.slug).to eq("my-awesome-post")
    end

    it "does not override existing slug" do
      post = create(:post, title: "My Post", slug: "custom-slug")
      expect(post.slug).to eq("custom-slug")
    end
  end

  describe "body sanitization" do
    # Regression: sanitize's `attributes:` option only accepts a flat list;
    # the per-tag hash previously passed was silently ignored, which stripped
    # EVERY attribute (img src/alt, a href) from stored bodies — inline images
    # vanished from the public blog view.
    it "preserves safe attributes on media tags" do
      post = create(:post, body: '<p>x <img src="/rails/active_storage/blobs/redirect/k/p.png" alt="cover" class="img-inline" loading="lazy"></p>')
      expect(post.body).to include('src="/rails/active_storage/blobs/redirect/k/p.png"')
      expect(post.body).to include('alt="cover"')
      expect(post.body).to include('class="img-inline"')
      expect(post.body).to include('loading="lazy"')
    end

    it "preserves safe attributes on links and video" do
      post = create(:post, body: '<p><a href="https://example.com">site</a> <video src="/v.mp4" controls poster="/p.jpg"></video></p>')
      expect(post.body).to include('href="https://example.com"')
      expect(post.body).to include('controls')
      expect(post.body).to include('poster="/p.jpg"')
    end

    it "strips javascript: URLs" do
      post = create(:post, body: '<img src="javascript:alert(1)"><a href="javascript:alert(1)">x</a>')
      expect(post.body).not_to include('javascript:')
      expect(post.body).not_to include('src=')
    end

    it "strips non-whitelisted attributes like onerror" do
      post = create(:post, body: '<img src="/safe.png" onerror="alert(1)">')
      expect(post.body).to include('src="/safe.png"')
      expect(post.body).not_to include('onerror')
    end

    it "keeps horizontal rules in position between paragraphs" do
      post = create(:post, body: '<p>alpha</p><hr><p>beta</p>')
      expect(post.body).to eq('<p>alpha</p><hr><p>beta</p>')
    end
  end

  describe "cover crop" do
    let(:blob) { build_cover_blob(width: 4000, height: 3000) }

    it "accepts a valid 4:1 crop on a 4:3 cover" do
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.25
      post.cover_crop_y = 0.25
      post.cover_crop_w = 0.5

      expect(post).to be_valid
    end

    it "rejects an out-of-bounds crop" do
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.6
      post.cover_crop_y = 0.0
      post.cover_crop_w = 0.5

      expect(post).not_to be_valid
      expect(post.errors[:cover_crop]).to include("is out of bounds")
    end

    it "rejects a crop below the minimum width" do
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.4
      post.cover_crop_y = 0.3
      post.cover_crop_w = 0.1

      expect(post).not_to be_valid
      expect(post.errors[:cover_crop]).to include("is too small")
    end

    it "rejects a partial crop" do
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.1
      post.cover_crop_y = 0.1

      expect(post).not_to be_valid
      expect(post.errors[:cover_crop]).to include("requires x, y, and w")
    end

    it "clears crop values when no cover is attached" do
      post = create(:post, cover_crop_x: 0.1, cover_crop_y: 0.1, cover_crop_w: 0.5)

      expect(post).to be_valid
      expect([ post.cover_crop_x, post.cover_crop_y, post.cover_crop_w ]).to eq([ nil, nil, nil ])
    end

    it "analyzes an unanalyzed cover blob before validating the crop" do
      blob = build_cover_blob(analyze: false)
      expect(blob).not_to be_analyzed
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.25
      post.cover_crop_y = 0.25
      post.cover_crop_w = 0.5

      expect(post).to be_valid
      expect(blob.reload.metadata["width"]).to eq(4000)
    end

    it "rejects a crop when the cover image cannot be analyzed" do
      post = create(:post)
      post.cover_image.attach(build_unanalyzable_blob)
      post.cover_crop_x = 0.25
      post.cover_crop_y = 0.25
      post.cover_crop_w = 0.5

      expect(post).not_to be_valid
      expect(post.errors[:cover_crop]).to include(
        "cannot be computed: cover image could not be analyzed"
      )
    end

    it "returns nil crop for an unanalyzable cover" do
      post = create(:post)
      post.cover_image.attach(build_unanalyzable_blob)

      expect(post.cover_crop_object).to be_nil
      expect(post.cover_variant).to be_nil
    end

    it "treats an analyzer failure as an unusable cover" do
      post = create(:post)
      blob = build_cover_blob(analyze: false)
      post.cover_image.attach(blob)
      allow(blob).to receive(:analyzed?).and_return(false)
      allow(blob).to receive(:analyze).and_raise(Vips::Error, "boom")

      expect(post.cover_crop_object).to be_nil
      expect(post.cover_variant).to be_nil
    end

    it "derives a centre 4:1 crop for a legacy cover with no stored crop" do
      post = create(:post)
      post.cover_image.attach(blob)

      crop = post.cover_crop_object
      expect(crop.to_h).to eq({ x: 0.0, y: 0.25, w: 1.0 })
      expect(post.cover_display_dimensions).to eq([ 1600, 400 ])
    end

    it "uses the stored crop when present" do
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.25
      post.cover_crop_y = 0.25
      post.cover_crop_w = 0.5
      post.save!

      expect(post.cover_crop_object.to_h).to eq({ x: 0.25, y: 0.25, w: 0.5 })
      expect(post.cover_display_dimensions).to eq([ 1600, 400 ])
    end

    it "processes the crop variant to an exact 4:1 image without touching the source" do
      post = create(:post)
      post.cover_image.attach(blob)
      post.cover_crop_x = 0.25
      post.cover_crop_y = 0.25
      post.cover_crop_w = 0.5
      post.save!

      expect(variant_dimensions(post.cover_variant)).to eq([ 1600, 400 ])
      expect(post.cover_image.blob.metadata["width"]).to eq(4000)
      expect(post.cover_image.blob.metadata["height"]).to eq(3000)
    end

    it "does not upscale a small crop and stays exactly 4:1" do
      small = build_cover_blob(width: 1200, height: 1200, filename: "small.jpg")
      post = create(:post)
      post.cover_image.attach(small)
      post.cover_crop_x = 0.0
      post.cover_crop_y = 0.0
      post.cover_crop_w = 0.4
      post.save!

      expect(post.cover_display_dimensions).to eq([ 480, 120 ])
      expect(variant_dimensions(post.cover_variant)).to eq([ 480, 120 ])
    end

    it "returns nil crop and variant when there is no cover" do
      post = create(:post)

      expect(post.cover_crop_object).to be_nil
      expect(post.cover_variant).to be_nil
      expect(post.cover_display_dimensions).to be_nil
    end
  end
end
