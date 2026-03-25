require "rails_helper"

RSpec.describe Room, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:reservations) }
  end

  describe "factory" do
    it "creates a valid room" do
      expect(build(:room)).to be_valid
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:capacity) }
    it { is_expected.to validate_numericality_of(:capacity).only_integer.is_greater_than(0) }
  end

  describe "attributes" do
    subject(:room) { create(:room, name: "Sala A", capacity: 20) }

    it "stores name" do
      expect(room.name).to eq("Sala A")
    end

    it "stores capacity" do
      expect(room.capacity).to eq(20)
    end
  end
end
