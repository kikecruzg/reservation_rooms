require "rails_helper"

RSpec.describe "Api::V1::Reservations", type: :request do
  let(:user)  { create(:user, role: "user",  max_capacity_allowed: 20) }
  let(:admin) { create(:user, role: "admin", max_capacity_allowed: 100) }
  let(:room)  { create(:room, capacity: 10) }

  let(:monday) { next_monday }

  let(:valid_params) do
    {
      reservation: {
        user_id:   user.id,
        room_id:   room.id,
        starts_at: monday.change(hour: 10).iso8601,
        ends_at:   monday.change(hour: 11).iso8601,
        status:    "confirmed",
        recurring: "none"
      }
    }
  end

  # ─────────────────────────────────────────────────────────────────────
  describe "GET /api/v1/reservations" do
    it "returns all reservations" do
      create_list(:reservation, 3)
      get "/api/v1/reservations"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end

    it "filters by room_id" do
      create(:reservation, room: room)
      create(:reservation)
      get "/api/v1/reservations", params: { room_id: room.id }
      expect(JSON.parse(response.body).size).to eq(1)
    end

    it "filters by user_id" do
      create(:reservation, user: user)
      create(:reservation)
      get "/api/v1/reservations", params: { user_id: user.id }
      expect(JSON.parse(response.body).size).to eq(1)
    end

    it "filters active reservations" do
      create(:reservation, status: "confirmed")
      create(:reservation, :without_validations, status: "cancelled",
             starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      get "/api/v1/reservations", params: { active: "true" }
      expect(JSON.parse(response.body).size).to eq(1)
    end

    it "filters future reservations" do
      create(:reservation, starts_at: monday.change(hour: 9), ends_at: monday.change(hour: 10))
      create(:reservation, :without_validations,
             starts_at: 2.days.ago.change(hour: 9), ends_at: 2.days.ago.change(hour: 10))
      get "/api/v1/reservations", params: { future: "true" }
      expect(JSON.parse(response.body).size).to eq(1)
    end
  end

  # ─────────────────────────────────────────────────────────────────────
  describe "GET /api/v1/reservations/:id" do
    it "returns the reservation" do
      r = create(:reservation)
      get "/api/v1/reservations/#{r.id}"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(r.id)
    end

    it "returns 404 for unknown reservation" do
      get "/api/v1/reservations/0"
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to eq("Reservation not found")
    end
  end

  # ─────────────────────────────────────────────────────────────────────
  describe "POST /api/v1/reservations" do
    context "with valid params" do
      it "creates a single reservation and returns 201" do
        expect { post "/api/v1/reservations", params: valid_params }.to change(Reservation, :count).by(1)
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body).first["status"]).to eq("confirmed")
      end
    end

    context "BR1 – overlapping reservations" do
      it "returns 422 when room is already booked in that time slot" do
        create(:reservation, room: room, status: "confirmed",
               starts_at: monday.change(hour: 9), ends_at: monday.change(hour: 12))
        post "/api/v1/reservations", params: valid_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("already booked")
      end
    end

    context "BR2 – maximum 4 hours" do
      it "returns 422 when duration exceeds 4 hours" do
        params = valid_params.deep_merge(reservation: {
          starts_at: monday.change(hour: 9).iso8601,
          ends_at:   monday.change(hour: 14).iso8601
        })
        post "/api/v1/reservations", params: params
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("4 hours")
      end
    end

    context "BR3 – business hours" do
      it "returns 422 for a weekend reservation" do
        saturday = monday - 2.days
        params = valid_params.deep_merge(reservation: {
          starts_at: saturday.change(hour: 10).iso8601,
          ends_at:   saturday.change(hour: 11).iso8601
        })
        post "/api/v1/reservations", params: params
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("weekdays")
      end

      it "returns 422 when ends_at is after 18:00" do
        params = valid_params.deep_merge(reservation: {
          starts_at: monday.change(hour: 17).iso8601,
          ends_at:   (monday.change(hour: 18) + 30.minutes).iso8601
        })
        post "/api/v1/reservations", params: params
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "BR4 – capacity restriction" do
      it "returns 422 when room capacity exceeds user's max_capacity_allowed" do
        small_user = create(:user, role: "user", max_capacity_allowed: 5)
        big_room   = create(:room, capacity: 15)
        params = valid_params.deep_merge(reservation: { user_id: small_user.id, room_id: big_room.id })
        post "/api/v1/reservations", params: params
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("exceeds your maximum allowed capacity")
      end

      it "allows admin to book any room" do
        big_room = create(:room, capacity: 50)
        params   = valid_params.deep_merge(reservation: { user_id: admin.id, room_id: big_room.id })
        post "/api/v1/reservations", params: params
        expect(response).to have_http_status(:created)
      end
    end

    context "BR5 – active reservations limit" do
      it "returns 422 when user already has 3 active future reservations" do
        3.times do |i|
          create(:reservation, user: user,
                 starts_at: (monday + (i + 1).days).change(hour: 9),
                 ends_at:   (monday + (i + 1).days).change(hour: 10))
        end
        post "/api/v1/reservations", params: valid_params
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("active")
      end

      it "allows admin to have more than 3 active reservations" do
        3.times do |i|
          create(:reservation, user: admin,
                 starts_at: (monday + (i + 1).days).change(hour: 9),
                 ends_at:   (monday + (i + 1).days).change(hour: 10))
        end
        params = valid_params.deep_merge(reservation: { user_id: admin.id })
        post "/api/v1/reservations", params: params
        expect(response).to have_http_status(:created)
      end
    end

    context "BR7 – recurring reservations" do
      # Use admin to avoid BR5 limit when creating many occurrences
      let(:admin_params) { valid_params.deep_merge(reservation: { user_id: admin.id }) }

      it "creates one reservation per day up to recurring_until (admin, 5 weekdays)" do
        params = admin_params.deep_merge(reservation: {
          recurring:       "daily",
          recurring_until: (monday + 4.days).to_date.to_s
        })
        expect { post "/api/v1/reservations", params: params }.to change(Reservation, :count).by(5)
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body).size).to eq(5)
      end

      it "creates one reservation per week up to recurring_until" do
        params = admin_params.deep_merge(reservation: {
          recurring:       "weekly",
          recurring_until: (monday + 14.days).to_date.to_s
        })
        expect { post "/api/v1/reservations", params: params }.to change(Reservation, :count).by(3)
        expect(response).to have_http_status(:created)
      end

      it "creates NO reservations when any occurrence violates BR1 (all-or-nothing)" do
        # Block Wednesday
        create(:reservation, room: room, status: "confirmed",
               starts_at: (monday + 2.days).change(hour: 10),
               ends_at:   (monday + 2.days).change(hour: 11))
        params = admin_params.deep_merge(reservation: {
          recurring:       "daily",
          recurring_until: (monday + 4.days).to_date.to_s
        })
        expect { post "/api/v1/reservations", params: params }.not_to change(Reservation, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("already booked")
      end

      it "creates NO reservations when any occurrence falls on a weekend (BR3)" do
        # monday + 5 days = Saturday
        params = admin_params.deep_merge(reservation: {
          recurring:       "daily",
          recurring_until: (monday + 5.days).to_date.to_s
        })
        expect { post "/api/v1/reservations", params: params }.not_to change(Reservation, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "creates NO reservations when any occurrence violates BR4 (all-or-nothing)" do
        small_user = create(:user, role: "user", max_capacity_allowed: 5)
        big_room   = create(:room, capacity: 15)
        params = valid_params.deep_merge(reservation: {
          user_id:         small_user.id,
          room_id:         big_room.id,
          recurring:       "weekly",
          recurring_until: (monday + 7.days).to_date.to_s
        })
        expect { post "/api/v1/reservations", params: params }.not_to change(Reservation, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("exceeds your maximum allowed capacity")
      end

      it "returns 422 when batch would exceed BR5 limit for a regular user" do
        params = valid_params.deep_merge(reservation: {
          recurring:       "daily",
          recurring_until: (monday + 4.days).to_date.to_s
        })
        expect { post "/api/v1/reservations", params: params }.not_to change(Reservation, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"].join).to include("active")
      end
    end

    context "with invalid base params" do
      it "returns 422 when starts_at is missing" do
        post "/api/v1/reservations", params: { reservation: valid_params[:reservation].except(:starts_at) }
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"]).to be_present
      end

      it "returns 422 when status is invalid" do
        post "/api/v1/reservations", params: valid_params.deep_merge(reservation: { status: "pending" })
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  # ─────────────────────────────────────────────────────────────────────
  describe "PATCH /api/v1/reservations/:id/cancel" do
    context "BR6 – advance cancellation (> 60 minutes)" do
      it "cancels a reservation that starts far in the future" do
        reservation = create(:reservation, status: "confirmed",
                             starts_at: monday.change(hour: 10),
                             ends_at:   monday.change(hour: 11))
        patch "/api/v1/reservations/#{reservation.id}/cancel"
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["status"]).to eq("cancelled")
      end

      it "returns 422 when start is within 60 minutes" do
        reservation = build(:reservation, :without_validations, status: "confirmed",
                            starts_at: 30.minutes.from_now, ends_at: 90.minutes.from_now)
        reservation.save!(validate: false)
        patch "/api/v1/reservations/#{reservation.id}/cancel"
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["error"]).to include("60 minutes")
      end

      it "returns 422 when start is exactly 60 minutes away (boundary)" do
        reservation = build(:reservation, :without_validations, status: "confirmed",
                            starts_at: 60.minutes.from_now, ends_at: 120.minutes.from_now)
        reservation.save!(validate: false)
        patch "/api/v1/reservations/#{reservation.id}/cancel"
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns 422 when start is in the past" do
        reservation = build(:reservation, :without_validations, status: "confirmed",
                            starts_at: 1.hour.ago, ends_at: 30.minutes.ago)
        reservation.save!(validate: false)
        patch "/api/v1/reservations/#{reservation.id}/cancel"
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "returns 422 when already cancelled" do
      reservation = build(:reservation, :without_validations, status: "cancelled",
                         starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      reservation.save!(validate: false)
      patch "/api/v1/reservations/#{reservation.id}/cancel"
      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)["error"]).to eq("Reservation is already cancelled")
    end

    it "returns 404 when reservation does not exist" do
      patch "/api/v1/reservations/0/cancel"
      expect(response).to have_http_status(:not_found)
    end
  end

  def next_monday
    today = Time.current.beginning_of_day
    days  = (1 - today.wday) % 7
    days  = 7 if days.zero?
    today + days.days
  end
end
