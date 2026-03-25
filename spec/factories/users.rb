FactoryBot.define do
  factory :user do
    name { Faker::Name.name }
    email { Faker::Internet.unique.email }
    max_capacity_allowed { 10 }
    role { "user" }
  end
end
