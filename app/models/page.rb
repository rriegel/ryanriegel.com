class Page < ApplicationRecord
  include SanitizableBody

  validates :slug, presence: true, uniqueness: true
  validates :title, presence: true
  validates :body, presence: true
end
