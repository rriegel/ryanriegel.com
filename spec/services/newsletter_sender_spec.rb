require "rails_helper"

RSpec.describe NewsletterSender do
  let(:post) { create(:post, :published) }

  before { ActionMailer::Base.deliveries.clear }

  it "raises for a draft post" do
    draft = create(:post, :draft)
    expect { described_class.new(draft).call }.to raise_error(ArgumentError)
  end

  it "sends only to confirmed subscribers" do
    confirmed = create(:subscriber, :confirmed)
    create(:subscriber, :pending)
    create(:subscriber, :unsubscribed)

    result = described_class.new(post).call

    expect(result.sent).to eq(1)
    expect(ActionMailer::Base.deliveries.map(&:to).flatten).to eq([ confirmed.email ])
  end

  it "records one sent delivery per recipient and stamps newsletter_sent_at" do
    subscriber = create(:subscriber, :confirmed)

    described_class.new(post).call

    delivery = post.newsletter_deliveries.find_by(subscriber: subscriber)
    expect(delivery).to be_sent
    expect(delivery.sent_at).to be_present
    expect(post.reload.newsletter_sent_at).to be_present
  end

  it "is idempotent — a second call sends nothing" do
    create(:subscriber, :confirmed)
    described_class.new(post).call
    ActionMailer::Base.deliveries.clear

    result = described_class.new(post).call

    expect(result.sent).to eq(0)
    expect(result.failed).to eq(0)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "records a failure per recipient without stopping the loop" do
    first = create(:subscriber, :confirmed)
    second = create(:subscriber, :confirmed)
    allow(NewsletterMailer).to receive(:post_published).and_call_original
    allow(NewsletterMailer).to receive(:post_published)
      .with(having_attributes(email: first.email), post)
      .and_raise(StandardError, "Email address is not verified")

    result = described_class.new(post).call

    expect(result.sent).to eq(1)
    expect(result.failed).to eq(1)
    expect(result.remaining).to eq(1)
    failed = post.newsletter_deliveries.find_by(subscriber: first)
    expect(failed).to be_failed
    expect(failed.error).to include("Email address is not verified")
    expect(post.newsletter_deliveries.find_by(subscriber: second)).to be_sent
  end

  it "retries failed deliveries on the next call" do
    subscriber = create(:subscriber, :confirmed)
    NewsletterDelivery.create!(post: post, subscriber: subscriber, status: :failed, error: "boom")

    result = described_class.new(post).call

    expect(result.sent).to eq(1)
    expect(result.remaining).to eq(0)
    expect(post.newsletter_deliveries.find_by(subscriber: subscriber)).to be_sent
  end
end
