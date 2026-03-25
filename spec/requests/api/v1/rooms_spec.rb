require "rails_helper"

RSpec.describe "Api::V1::Rooms", type: :request do
  let(:admin) { create(:user, role: "admin") }
  let(:regular_user) { create(:user, role: "user") }
  let(:valid_params) { { room: { name: "Sala A", capacity: 10 } } }

  describe "GET /api/v1/rooms" do
    it "returns all rooms" do
      create_list(:room, 2)
      get "/api/v1/rooms"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(2)
    end

    it "returns an empty array when no rooms exist" do
      get "/api/v1/rooms"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq([])
    end
  end

  describe "GET /api/v1/rooms/:id" do
    it "returns the room" do
      room = create(:room)
      get "/api/v1/rooms/#{room.id}"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(room.id)
    end

    it "returns 404 for unknown room" do
      get "/api/v1/rooms/0"
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)["error"]).to eq("Room not found")
    end
  end

  describe "POST /api/v1/rooms (admin only)" do
    context "as admin" do
      it "creates a room and returns 201" do
        expect {
          post "/api/v1/rooms", params: valid_params, headers: { "X-User-Id" => admin.id }
        }.to change(Room, :count).by(1)
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)["name"]).to eq("Sala A")
      end
    end

    context "as regular user" do
      it "returns 403" do
        post "/api/v1/rooms", params: valid_params, headers: { "X-User-Id" => regular_user.id }
        expect(response).to have_http_status(:forbidden)
        expect(JSON.parse(response.body)["error"]).to include("admin access required")
      end
    end

    context "without X-User-Id header" do
      it "returns 403" do
        post "/api/v1/rooms", params: valid_params
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "with invalid params" do
      it "returns 422 when name is missing" do
        post "/api/v1/rooms", params: { room: { capacity: 10 } }, headers: { "X-User-Id" => admin.id }
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"]).to be_present
      end

      it "returns 422 when capacity is zero" do
        post "/api/v1/rooms", params: { room: { name: "X", capacity: 0 } }, headers: { "X-User-Id" => admin.id }
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns 422 when capacity is negative" do
        post "/api/v1/rooms", params: { room: { name: "X", capacity: -5 } }, headers: { "X-User-Id" => admin.id }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe "GET /api/v1/rooms/:id/availability?date=YYYY-MM-DD" do
    let(:room) { create(:room) }
    let(:monday) { next_monday }

    it "returns 404 for unknown room" do
      get "/api/v1/rooms/0/availability"
      expect(response).to have_http_status(:not_found)
    end

    it "returns room, date, available and reservations keys" do
      get "/api/v1/rooms/#{room.id}/availability", params: { date: monday.to_date.to_s }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.keys).to include("room", "date", "available", "reservations")
    end

    it "is available when no confirmed reservations exist on that date" do
      get "/api/v1/rooms/#{room.id}/availability", params: { date: monday.to_date.to_s }
      expect(JSON.parse(response.body)["available"]).to be true
    end

    it "is not available when a confirmed reservation exists on that date" do
      create(:reservation, room: room, status: "confirmed",
             starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      get "/api/v1/rooms/#{room.id}/availability", params: { date: monday.to_date.to_s }
      expect(JSON.parse(response.body)["available"]).to be false
    end

    it "is available when the only reservation on that date is cancelled" do
      create(:reservation, room: room, status: "cancelled",
             starts_at: monday.change(hour: 10), ends_at: monday.change(hour: 11))
      get "/api/v1/rooms/#{room.id}/availability", params: { date: monday.to_date.to_s }
      expect(JSON.parse(response.body)["available"]).to be true
    end
  end

  def next_monday
    today = Time.current.beginning_of_day
    days  = (1 - today.wday) % 7
    days  = 7 if days == 0
    today + days.days
  end
end
