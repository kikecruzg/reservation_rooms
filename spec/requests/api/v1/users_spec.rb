require "rails_helper"

RSpec.describe "Api::V1::Users", type: :request do
  let(:valid_params) { { user: { name: "Ana López", email: "ana@example.com", max_capacity_allowed: 5, role: "user" } } }

  describe "GET /api/v1/users" do
    it "returns all users" do
      create_list(:user, 3)
      get "/api/v1/users"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end

    it "returns an empty array when no users exist" do
      get "/api/v1/users"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq([])
    end
  end

  describe "GET /api/v1/users/:id" do
    context "when the user exists" do
      it "returns the user" do
        user = create(:user)
        get "/api/v1/users/#{user.id}"
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["id"]).to eq(user.id)
      end
    end

    context "when the user does not exist" do
      it "returns 404" do
        get "/api/v1/users/0"
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)["error"]).to eq("User not found")
      end
    end
  end

  describe "POST /api/v1/users" do
    context "with valid params" do
      it "creates a user and returns 201" do
        expect { post "/api/v1/users", params: valid_params }.to change(User, :count).by(1)
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)["email"]).to eq("ana@example.com")
      end
    end

    context "with invalid params" do
      it "returns 422 when email is missing" do
        post "/api/v1/users", params: { user: { name: "Ana", role: "user" } }
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"]).to be_present
      end

      it "returns 422 when name is missing" do
        post "/api/v1/users", params: { user: { email: "x@example.com", role: "user", max_capacity_allowed: 5 } }
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)["errors"]).to be_present
      end

      it "returns 422 when role is invalid" do
        post "/api/v1/users", params: { user: valid_params[:user].merge(role: "superadmin") }
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns 422 when email is duplicated" do
        create(:user, email: "ana@example.com")
        post "/api/v1/users", params: valid_params
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end
end
