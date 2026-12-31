require "rails_helper"

RSpec.describe NewsletterMailer, type: :mailer do
  let(:subscriber) { create(:subscriber, :confirmed) }

  describe "#confirm_subscription" do
    let(:mail) { described_class.confirm_subscription(subscriber) }

    it "addresses the subscriber from the newsletter sender" do
      expect(mail.to).to eq([ subscriber.email ])
      expect(mail.from).to eq([ "newsletter@ryanriegel.com" ])
      expect(mail.subject).to eq("Confirm your subscription to ryanriegel.com")
    end

    it "includes the confirmation URL in both parts" do
      confirm_path = "/api/v1/subscriptions/confirm?token=#{subscriber.confirmation_token}"
      expect(mail.text_part.body.to_s).to include("https://ryanriegel.com#{confirm_path}")
      expect(mail.html_part.body.to_s).to include("https://ryanriegel.com#{confirm_path}")
    end
  end

  describe "#post_published" do
    let(:post) do
      create(:post, :published, title: "Hello World", excerpt: "A short excerpt", body: "<p>Body text</p>")
    end
    let(:mail) { described_class.post_published(subscriber, post) }

    it "addresses the subscriber with the post title as subject" do
      expect(mail.to).to eq([ subscriber.email ])
      expect(mail.from).to eq([ "newsletter@ryanriegel.com" ])
      expect(mail.subject).to eq("Hello World")
    end

    it "sets one-click List-Unsubscribe headers" do
      expect(mail["List-Unsubscribe"].value).to include(
        "https://ryanriegel.com/api/v1/subscriptions/unsubscribe?token=#{subscriber.unsubscribe_token}"
      )
      expect(mail["List-Unsubscribe-Post"].value).to eq("List-Unsubscribe=One-Click")
    end

    it "links to the article and unsubscribe page in both parts" do
      post_url = "https://ryanriegel.com/articles/#{post.slug}"
      unsubscribe_url = "https://ryanriegel.com/subscribe/unsubscribe?token=#{subscriber.unsubscribe_token}"

      [ mail.text_part.body.to_s, mail.html_part.body.to_s ].each do |body|
        expect(body).to include(post_url)
        expect(body).to include(unsubscribe_url)
      end
    end

    it "renders the excerpt" do
      expect(mail.text_part.body.to_s).to include("A short excerpt")
      expect(mail.html_part.body.to_s).to include("A short excerpt")
    end

    it "falls back to the stripped body when the excerpt is blank" do
      post.update!(excerpt: "")
      expect(mail.text_part.body.to_s).to include("Body text")
    end

    it "omits the cover image when there is none" do
      expect(mail.html_part.body.to_s).not_to include("<img")
    end

    it "absolutizes the cover image URL when a cover is attached" do
      post.cover_image.attach(
        io: StringIO.new("cover-bytes"), filename: "cover.png", content_type: "image/png"
      )
      expect(mail.html_part.body.to_s).to match(%r{<img src="https://ryanriegel\.com/rails/active_storage/})
    end
  end
end
