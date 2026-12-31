FactoryBot.define do
  factory :newsletter_delivery do
    post
    subscriber
    status { :pending }
  end
end
