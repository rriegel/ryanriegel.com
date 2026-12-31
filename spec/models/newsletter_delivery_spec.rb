require "rails_helper"

RSpec.describe NewsletterDelivery, type: :model do
  describe "associations" do
    it { should belong_to(:post) }
    it { should belong_to(:subscriber) }
  end

  describe "enums" do
    it { should define_enum_for(:status).with_values(pending: 0, sent: 1, failed: 2) }
  end

  it "defaults to pending" do
    delivery = create(:newsletter_delivery)
    expect(delivery).to be_pending
  end

  it "does not allow two deliveries for the same post and subscriber" do
    delivery = create(:newsletter_delivery)
    duplicate = build(:newsletter_delivery, post: delivery.post, subscriber: delivery.subscriber)
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
