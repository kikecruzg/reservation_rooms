FactoryBot.define do
  factory :room do
    name { Faker::Lorem.unique.word.capitalize }
    capacity { 10 }
  end
end
