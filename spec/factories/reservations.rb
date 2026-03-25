FactoryBot.define do
  factory :reservation do
    association :user
    association :room
    starts_at do
      today = Time.current.beginning_of_day
      days  = (1 - today.wday) % 7
      days  = 7 if days.zero?
      (today + days.days).change(hour: 10, min: 0, sec: 0)
    end
    ends_at do
      today = Time.current.beginning_of_day
      days  = (1 - today.wday) % 7
      days  = 7 if days.zero?
      (today + days.days).change(hour: 11, min: 0, sec: 0)
    end
    status    { "confirmed" }
    recurring { "none" }

    trait :without_validations do
      to_create { |r| r.save!(validate: false) }
    end
  end
end
