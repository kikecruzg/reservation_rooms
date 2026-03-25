require "rails_helper"

RSpec.describe Reservation, type: :model do
  # Helper: next Monday at given hour
  def next_monday_at(hour)
    today = Time.current.beginning_of_day
    days  = (1 - today.wday) % 7
    days  = 7 if days.zero?
    (today + days.days).change(hour: hour, min: 0, sec: 0)
  end

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:room) }
  end

  describe "factory" do
    it "creates a valid reservation" do
      expect(build(:reservation)).to be_valid
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:starts_at) }
    it { is_expected.to validate_presence_of(:status) }
    it { is_expected.to validate_inclusion_of(:status).in_array(%w[confirmed cancelled]) }
    it { is_expected.to validate_presence_of(:recurring) }
    it { is_expected.to validate_inclusion_of(:recurring).in_array(%w[none daily weekly]) }

    describe "ends_at_must_be_after_starts_at" do
      it "is invalid when ends_at equals starts_at" do
        time = next_monday_at(10)
        reservation = build(:reservation, starts_at: time, ends_at: time)
        expect(reservation).not_to be_valid
        expect(reservation.errors[:ends_at]).to include("must be after the start time")
      end

      it "is invalid when ends_at is before starts_at" do
        reservation = build(:reservation,
          starts_at: next_monday_at(11),
          ends_at:   next_monday_at(10))
        expect(reservation).not_to be_valid
      end
    end

    describe "BR2 – maximum 4 hours" do
      it "is invalid when duration exceeds 4 hours" do
        reservation = build(:reservation,
          starts_at: next_monday_at(9),
          ends_at:   next_monday_at(14))
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base]).to include("Reservation cannot exceed 4 hours")
      end

      it "is valid when duration is exactly 4 hours" do
        reservation = build(:reservation,
          starts_at: next_monday_at(9),
          ends_at:   next_monday_at(13))
        expect(reservation).to be_valid
      end
    end

    describe "BR3 – business hours weekdays 9:00–18:00" do
      it "is invalid on Saturday" do
        saturday = Time.current.beginning_of_day.change(hour: 10)
        saturday += (6 - saturday.wday) % 7 == 0 ? 7.days : ((6 - saturday.wday) % 7).days
        reservation = build(:reservation,
          starts_at: saturday,
          ends_at:   saturday + 1.hour)
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base]).to include("Reservations can only be made on weekdays (Monday–Friday)")
      end

      it "is invalid on Sunday" do
        sunday = next_monday_at(10) - 1.day
        reservation = build(:reservation,
          starts_at: sunday,
          ends_at:   sunday + 1.hour)
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base]).to include("Reservations can only be made on weekdays (Monday–Friday)")
      end

      it "is invalid when starts_at is before 9:00 AM" do
        reservation = build(:reservation,
          starts_at: next_monday_at(8),
          ends_at:   next_monday_at(9))
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base]).to include("Reservations must be between 9:00 AM and 6:00 PM")
      end

      it "is invalid when ends_at is after 6:00 PM" do
        reservation = build(:reservation,
          starts_at: next_monday_at(17),
          ends_at:   next_monday_at(18) + 30.minutes)
        expect(reservation).not_to be_valid
      end

      it "is valid within business hours on a weekday" do
        reservation = build(:reservation,
          starts_at: next_monday_at(10),
          ends_at:   next_monday_at(11))
        expect(reservation).to be_valid
      end
    end

    describe "BR1 – no overlapping reservations" do
      let(:room) { create(:room) }

      it "is valid when a new reservation starts exactly when another ends (adjacent)" do
        create(:reservation, room: room,
               starts_at: next_monday_at(9),
               ends_at:   next_monday_at(10))

        reservation = build(:reservation, room: room,
                            starts_at: next_monday_at(10),
                            ends_at:   next_monday_at(11))
        expect(reservation).to be_valid
      end

      it "is invalid when it overlaps an existing confirmed reservation" do
        create(:reservation, room: room,
               starts_at: next_monday_at(10),
               ends_at:   next_monday_at(12))

        reservation = build(:reservation, room: room,
                            starts_at: next_monday_at(11),
                            ends_at:   next_monday_at(13))
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base]).to include("Room is already booked for this time period")
      end

      it "is valid when it does not overlap any confirmed reservation" do
        create(:reservation, room: room,
               starts_at: next_monday_at(10),
               ends_at:   next_monday_at(12))

        reservation = build(:reservation, room: room,
                            starts_at: next_monday_at(13),
                            ends_at:   next_monday_at(14))
        expect(reservation).to be_valid
      end

      it "is valid when the existing overlapping reservation is cancelled" do
        create(:reservation, room: room, status: "cancelled",
               starts_at: next_monday_at(10),
               ends_at:   next_monday_at(12))

        reservation = build(:reservation, room: room,
                            starts_at: next_monday_at(10),
                            ends_at:   next_monday_at(12))
        expect(reservation).to be_valid
      end
    end

    describe "BR4 – room capacity ≤ user's max_capacity_allowed" do
      it "is invalid when a regular user books a room above their capacity limit" do
        user = create(:user, role: "user", max_capacity_allowed: 5)
        room = create(:room, capacity: 10)
        reservation = build(:reservation, user: user, room: room)
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base].first).to include("exceeds your maximum allowed capacity")
      end

      it "is valid when a regular user books a room within their capacity limit" do
        user = create(:user, role: "user", max_capacity_allowed: 10)
        room = create(:room, capacity: 8)
        reservation = build(:reservation, user: user, room: room)
        expect(reservation).to be_valid
      end

      it "allows an admin to book any room regardless of capacity" do
        admin = create(:user, role: "admin", max_capacity_allowed: 0)
        room  = create(:room, capacity: 100)
        reservation = build(:reservation, user: admin, room: room)
        expect(reservation).to be_valid
      end
    end

    describe "BR5 – max 3 active reservations for regular users" do
      let(:user) { create(:user, role: "user") }
      let(:room) { create(:room) }

      it "is invalid when user already has 3 active future reservations" do
        3.times do |i|
          create(:reservation, user: user,
                 starts_at: (next_monday_at(9) + i.days + 1.day),
                 ends_at:   (next_monday_at(10) + i.days + 1.day))
        end
        reservation = build(:reservation, user: user, room: room,
                            starts_at: next_monday_at(14),
                            ends_at:   next_monday_at(15))
        expect(reservation).not_to be_valid
        expect(reservation.errors[:base]).to include("You already have 3 active reservations (maximum for non-admin users)")
      end

      it "is valid when user has fewer than 3 active future reservations" do
        2.times do |i|
          create(:reservation, user: user,
                 starts_at: (next_monday_at(9) + i.days + 1.day),
                 ends_at:   (next_monday_at(10) + i.days + 1.day))
        end
        reservation = build(:reservation, user: user, room: room,
                            starts_at: next_monday_at(14),
                            ends_at:   next_monday_at(15))
        expect(reservation).to be_valid
      end

      it "does not limit admins" do
        admin = create(:user, role: "admin")
        3.times do |i|
          create(:reservation, user: admin,
                 starts_at: (next_monday_at(9) + i.days + 1.day),
                 ends_at:   (next_monday_at(10) + i.days + 1.day))
        end
        reservation = build(:reservation, user: admin, room: room,
                            starts_at: next_monday_at(14),
                            ends_at:   next_monday_at(15))
        expect(reservation).to be_valid
      end

      it "does not count cancelled reservations toward the limit" do
        3.times do |i|
          create(:reservation, :without_validations, user: user, status: "cancelled",
                 starts_at: (next_monday_at(9) + i.days + 1.day),
                 ends_at:   (next_monday_at(10) + i.days + 1.day))
        end
        reservation = build(:reservation, user: user, room: room,
                            starts_at: next_monday_at(14),
                            ends_at:   next_monday_at(15))
        expect(reservation).to be_valid
      end

      it "does not count past reservations toward the limit" do
        3.times do |i|
          create(:reservation, :without_validations, user: user,
                 starts_at: (i + 1).days.ago.change(hour: 9),
                 ends_at:   (i + 1).days.ago.change(hour: 10))
        end
        reservation = build(:reservation, user: user, room: room,
                            starts_at: next_monday_at(14),
                            ends_at:   next_monday_at(15))
        expect(reservation).to be_valid
      end
    end
  end

  describe "attributes" do
    subject(:reservation) do
      create(:reservation,
             starts_at:       next_monday_at(10),
             ends_at:         next_monday_at(11),
             status:          "confirmed",
             recurring:       "weekly",
             recurring_until: Date.today + 1.month)
    end

    it "stores status" do
      expect(reservation.status).to eq("confirmed")
    end

    it "stores recurring" do
      expect(reservation.recurring).to eq("weekly")
    end

    it "stores recurring_until" do
      expect(reservation.recurring_until).to eq(Date.today + 1.month)
    end

    it "has starts_at before ends_at" do
      expect(reservation.starts_at).to be < reservation.ends_at
    end
  end
end
