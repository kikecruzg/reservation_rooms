require "rails_helper"

RSpec.describe User, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:reservations) }
  end

  describe "factory" do
    it "creates a valid user" do
      expect(build(:user)).to be_valid
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_uniqueness_of(:email) }
    it { is_expected.to validate_presence_of(:max_capacity_allowed) }
    it { is_expected.to validate_numericality_of(:max_capacity_allowed).only_integer.is_greater_than_or_equal_to(0) }
    it { is_expected.to validate_presence_of(:role) }
    it { is_expected.to validate_inclusion_of(:role).in_array(%w[admin user]) }
  end

  describe "attributes" do
    subject(:user) { create(:user, name: "Ana López", email: "ana@example.com", max_capacity_allowed: 5) }

    it "stores name" do
      expect(user.name).to eq("Ana López")
    end

    it "stores email" do
      expect(user.email).to eq("ana@example.com")
    end

    it "stores max_capacity_allowed" do
      expect(user.max_capacity_allowed).to eq(5)
    end
  end
end
