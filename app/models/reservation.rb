class Reservation < ApplicationRecord
  belongs_to :user
  belongs_to :room

  attr_accessor :skip_br5_validation

  validates :starts_at, presence: true
  validates :status, presence: true, inclusion: { in: %w[confirmed cancelled] }
  validates :recurring, presence: true, inclusion: { in: %w[none daily weekly] }
  validate :ends_at_must_be_after_starts_at
  validate :duration_within_4_hours                                     # BR2
  validate :within_business_hours                                       # BR3
  validate :no_overlapping_reservations                                 # BR1
  validate :room_within_user_capacity                                   # BR4
  validate :user_active_reservations_limit, unless: :skip_br5_validation # BR5

  scope :active,      -> { where(status: "confirmed") }
  scope :for_room,    ->(room_id) { where(room_id: room_id) }
  scope :for_user,    ->(user_id) { where(user_id: user_id) }
  scope :overlapping, ->(starts, ends) { active.where("ends_at > ? AND starts_at < ?", starts, ends) }
  scope :future,      -> { where("starts_at > ?", Time.current) }

  private

  def ends_at_must_be_after_starts_at
    return if ends_at.blank? || starts_at.blank?
    errors.add(:ends_at, "must be after the start time") if ends_at <= starts_at
  end

  # BR2 – maximum 4 hours
  def duration_within_4_hours
    return if starts_at.blank? || ends_at.blank?
    errors.add(:base, "Reservation cannot exceed 4 hours") if (ends_at - starts_at) > 4.hours
  end

  # BR3 – weekdays 9:00–18:00
  def within_business_hours
    return if starts_at.blank? || ends_at.blank?

    if starts_at.wday == 0 || starts_at.wday == 6
      errors.add(:base, "Reservations can only be made on weekdays (Monday–Friday)")
      return
    end

    day_open  = starts_at.change(hour: 9,  min: 0, sec: 0)
    day_close = starts_at.change(hour: 18, min: 0, sec: 0)

    if starts_at < day_open || ends_at > day_close
      errors.add(:base, "Reservations must be between 9:00 AM and 6:00 PM")
    end
  end

  # BR1 – no overlapping active reservations for same room
  def no_overlapping_reservations
    return if room_id.blank? || starts_at.blank? || ends_at.blank?
    return if status == "cancelled"

    conflict = Reservation.active
                          .where(room_id: room_id)
                          .where.not(id: id)
                          .where("ends_at > ? AND starts_at < ?", starts_at, ends_at)
                          .exists?

    errors.add(:base, "Room is already booked for this time period") if conflict
  end

  # BR4 – room capacity must not exceed user's max_capacity_allowed (non-admins)
  def room_within_user_capacity
    return if user.blank? || room.blank? || user.role == "admin"
    if room.capacity > user.max_capacity_allowed
      errors.add(:base, "Room capacity (#{room.capacity}) exceeds your maximum allowed capacity (#{user.max_capacity_allowed})")
    end
  end

  # BR5 – non-admins limited to 3 active future reservations
  def user_active_reservations_limit
    return if user.blank? || user.role == "admin"
    count = user.reservations.active.future.where.not(id: id).count
    if count >= 3
      errors.add(:base, "You already have 3 active reservations (maximum for non-admin users)")
    end
  end
end
