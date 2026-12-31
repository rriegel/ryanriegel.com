FactoryBot.define do
  factory :subscriber do
    sequence(:email) { |n| "reader#{n}@example.com" }
    status { :pending }

    trait :confirmed do
      status { :confirmed }
      confirmed_at { Time.current }
    end

    trait :unsubscribed do
      status { :unsubscribed }
      unsubscribed_at { Time.current }
    end
  end
end
