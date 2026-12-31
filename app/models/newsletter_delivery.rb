class NewsletterDelivery < ApplicationRecord
  belongs_to :post
  belongs_to :subscriber

  enum :status, { pending: 0, sent: 1, failed: 2 }
end
