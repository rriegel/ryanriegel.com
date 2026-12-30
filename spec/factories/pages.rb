FactoryBot.define do
  factory :page do
    sequence(:slug) { |n| "page-#{n}" }
    title { "About" }
    body { "<p>Some page content</p>" }
  end
end
