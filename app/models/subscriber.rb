class Subscriber < ApplicationRecord
  before_validation :normalize_email
  before_validation :ensure_tokens, on: :create

  validates :email, presence: true, uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :confirmation_token, :unsubscribe_token, presence: true

  enum :status, { pending: 0, confirmed: 1, unsubscribed: 2 }

  scope :confirmed, -> { where(status: :confirmed) }

  def confirm!
    return if confirmed?
    update!(status: :confirmed, confirmed_at: Time.current)
  end

  def unsubscribe!
    return if unsubscribed?
    update!(status: :unsubscribed, unsubscribed_at: Time.current)
  end

  # Re-subscribe an unsubscribed address: fresh tokens, back to pending.
  def restart!
    update!(
      status: :pending,
      confirmation_token: self.class.generate_token,
      unsubscribe_token: self.class.generate_token,
      confirmed_at: nil,
      unsubscribed_at: nil
    )
  end

  def self.generate_token
    SecureRandom.urlsafe_base64(32)
  end

  private

  def normalize_email
    self.email = email.to_s.strip.downcase
  end

  def ensure_tokens
    self.confirmation_token ||= self.class.generate_token
    self.unsubscribe_token ||= self.class.generate_token
  end
end
