class User < ApplicationRecord
  has_many :reservations, dependent: :destroy

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true
  validates :max_capacity_allowed, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :role, presence: true, inclusion: { in: %w[admin user] }
end
