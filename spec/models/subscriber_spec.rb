require "rails_helper"

RSpec.describe Subscriber, type: :model do
  describe "validations" do
    subject { create(:subscriber) }

    it { should validate_presence_of(:email) }

    it "rejects a duplicate email" do
      create(:subscriber, email: "dup@example.com")
      subscriber = build(:subscriber, email: "dup@example.com")
      expect(subscriber).not_to be_valid
      expect(subscriber.errors[:email]).to be_present
    end

    it "rejects an invalid email" do
      subscriber = build(:subscriber, email: "not-an-email")
      expect(subscriber).not_to be_valid
      expect(subscriber.errors[:email]).to be_present
    end

    it "accepts a valid email" do
      expect(build(:subscriber, email: "reader@example.com")).to be_valid
    end
  end

  describe "email normalization" do
    it "strips and downcases the email before validation" do
      subscriber = create(:subscriber, email: "  Reader@Example.COM  ")
      expect(subscriber.email).to eq("reader@example.com")
    end

    it "prevents duplicates that differ only by case" do
      create(:subscriber, email: "dup@example.com")
      duplicate = build(:subscriber, email: "DUP@example.com")
      expect(duplicate).not_to be_valid
    end
  end

  describe "tokens" do
    it "generates confirmation and unsubscribe tokens on create" do
      subscriber = create(:subscriber)
      expect(subscriber.confirmation_token).to be_present
      expect(subscriber.unsubscribe_token).to be_present
      expect(subscriber.confirmation_token).not_to eq(subscriber.unsubscribe_token)
    end

    it "generates unique tokens across subscribers" do
      tokens = 3.times.map { create(:subscriber).confirmation_token }
      expect(tokens.uniq.length).to eq(3)
    end
  end

  describe "enums" do
    it { should define_enum_for(:status).with_values(pending: 0, confirmed: 1, unsubscribed: 2) }
  end

  describe "scopes" do
    let!(:pending_subscriber) { create(:subscriber) }
    let!(:confirmed_subscriber) { create(:subscriber, :confirmed) }
    let!(:unsubscribed_subscriber) { create(:subscriber, :unsubscribed) }

    it "returns only confirmed subscribers" do
      expect(Subscriber.confirmed).to include(confirmed_subscriber)
      expect(Subscriber.confirmed).not_to include(pending_subscriber, unsubscribed_subscriber)
    end
  end

  describe "#confirm!" do
    it "marks a pending subscriber confirmed and stamps confirmed_at" do
      subscriber = create(:subscriber)
      expect { subscriber.confirm! }.to change { subscriber.reload.status }.from("pending").to("confirmed")
      expect(subscriber.confirmed_at).to be_present
    end

    it "is idempotent and does not move confirmed_at" do
      subscriber = create(:subscriber, :confirmed, confirmed_at: 2.days.ago)
      original = subscriber.confirmed_at
      subscriber.confirm!
      expect(subscriber.reload.confirmed_at).to eq(original)
    end
  end

  describe "#unsubscribe!" do
    it "marks a confirmed subscriber unsubscribed and stamps unsubscribed_at" do
      subscriber = create(:subscriber, :confirmed)
      subscriber.unsubscribe!
      expect(subscriber.reload).to be_unsubscribed
      expect(subscriber.unsubscribed_at).to be_present
    end

    it "is idempotent" do
      subscriber = create(:subscriber, :unsubscribed, unsubscribed_at: 1.day.ago)
      original = subscriber.unsubscribed_at
      subscriber.unsubscribe!
      expect(subscriber.reload.unsubscribed_at).to eq(original)
    end
  end

  describe "#restart!" do
    it "returns an unsubscribed subscriber to pending with fresh tokens" do
      subscriber = create(:subscriber, :unsubscribed)
      old_confirmation = subscriber.confirmation_token
      old_unsubscribe = subscriber.unsubscribe_token

      subscriber.restart!

      subscriber.reload
      expect(subscriber).to be_pending
      expect(subscriber.confirmation_token).not_to eq(old_confirmation)
      expect(subscriber.unsubscribe_token).not_to eq(old_unsubscribe)
      expect(subscriber.confirmed_at).to be_nil
      expect(subscriber.unsubscribed_at).to be_nil
    end
  end
end
